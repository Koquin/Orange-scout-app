package com.orangescout.sync;

import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@RestController
class SyncController {
    static final List<String> METRICS = List.of(
        "threePointers", "twoPointers", "onePointers", "missedThreePointers",
        "missedTwoPointers", "missedOnePointers", "steals", "turnovers", "blocks",
        "assists", "offensiveRebounds", "defensiveRebounds", "fouls", "courtSeconds"
    );
    private static final int MAX_BODY = 256 * 1024;
    private final StatisticsSink sink;
    private final CityResolver cities;
    private final JsonMapper json;
    private final Map<String, Window> limits = new ConcurrentHashMap<>();

    SyncController(StatisticsSink sink, CityResolver cities, JsonMapper json) {
        this.sink = sink;
        this.cities = cities;
        this.json = json;
    }

    @GetMapping("/health")
    Map<String, String> health() {
        return Map.of("status", "ok");
    }

    @PostMapping(path = "/v1/matches", consumes = "application/json")
    Map<String, Object> upload(HttpServletRequest request) throws IOException {
        limit(request.getRemoteAddr());
        byte[] body = request.getInputStream().readNBytes(MAX_BODY + 1);
        if (body.length > MAX_BODY) {
            throw new ResponseStatusException(HttpStatus.CONTENT_TOO_LARGE);
        }
        JsonNode root;
        try {
            root = json.readTree(body);
        } catch (RuntimeException invalid) {
            throw bad("JSON inválido");
        }
        JsonNode matches = root.path("matches");
        if (!matches.isArray() || matches.isEmpty() || matches.size() > 10) {
            throw bad("Envie de uma a dez partidas");
        }
        var valid = new ArrayList<Match>();
        var ids = new HashSet<String>();
        for (JsonNode match : matches) {
            Match parsed = parse(match);
            if (!ids.add(parsed.id())) throw bad("Partida repetida no lote");
            valid.add(parsed);
        }
        if (!sink.configured()) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE);
        var rows = valid.parallelStream().map(match -> new StatisticsSink.Row(
            match.id(), match.date(), match.mode(), match.score1(), match.score2(),
            cities.resolve(match.location()), match.players()
        )).toList();
        sink.insert(rows);
        return Map.of("accepted", valid.stream().map(Match::id).toList());
    }

    private Match parse(JsonNode node) {
        String id = node.path("id").asText("");
        if (!id.matches("[a-f0-9]{32}")) throw bad("Identificador inválido");
        String date = node.path("date").asText("");
        try {
            if (!date.matches("\\d{4}-\\d{2}-\\d{2}")) throw bad("Data inválida");
            LocalDate.parse(date);
        } catch (DateTimeParseException invalid) {
            throw bad("Data inválida");
        }
        String mode = node.path("mode").asText("").trim().toLowerCase(Locale.ROOT)
            .replace(" ", "").replace('×', 'x');
        if (!Set.of("1x1", "3x3", "5x5").contains(mode)) throw bad("Formato inválido");
        JsonNode scores = node.path("scores");
        if (!scores.isArray() || scores.size() != 2) throw bad("Placar inválido");
        int score1 = metric(scores.get(0));
        int score2 = metric(scores.get(1));
        JsonNode inputPlayers = node.path("players");
        if (!inputPlayers.isArray() || inputPlayers.isEmpty() || inputPlayers.size() > 250) {
            throw bad("Elenco inválido");
        }
        var players = new ArrayList<Map<String, Integer>>();
        for (JsonNode player : inputPlayers) {
            int side = metric(player.path("side"));
            if (side != 1 && side != 2) throw bad("Time inválido");
            var result = new java.util.LinkedHashMap<String, Integer>();
            result.put("side", side);
            for (String key : METRICS) result.put(key, metric(player.path(key)));
            players.add(result);
        }
        return new Match(id, date, mode, score1, score2, node.path("location"), players);
    }

    private static int metric(JsonNode value) {
        if (!value.isIntegralNumber() || !value.canConvertToInt() || value.intValue() < 0 || value.intValue() > 172800) {
            throw bad("Métrica fora do intervalo");
        }
        return value.intValue();
    }

    private synchronized void limit(String address) {
        long minute = System.currentTimeMillis() / 60_000;
        if (limits.size() >= 8192 && !limits.containsKey(address)) {
            limits.values().removeIf(value -> value.minute() < minute);
            if (limits.size() >= 8192) throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS);
        }
        Window old = limits.get(address);
        int count = old == null || old.minute() != minute ? 1 : old.count() + 1;
        if (count > 30) throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS);
        limits.put(address, new Window(minute, count));
    }

    private static ResponseStatusException bad(String reason) {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, reason);
    }

    private record Window(long minute, int count) {}
    private record Match(String id, String date, String mode, int score1, int score2,
                         JsonNode location, List<Map<String, Integer>> players) {}
}
