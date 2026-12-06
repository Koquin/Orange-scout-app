package com.orangescout.sync;

import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@RestController
class TeamReportController {
    private static final int MAX_BODY = 128 * 1024;
    private final JsonMapper json;
    private final TeamReportGenerator generator;
    private final int dailyLimit;
    private final Map<String, Integer> addressCounts = new HashMap<>();
    private LocalDate quotaDate;
    private int dailyCount;

    TeamReportController(JsonMapper json, TeamReportGenerator generator,
                         @Value("${orange.report-daily-limit}") int dailyLimit) {
        this.json = json;
        this.generator = generator;
        this.dailyLimit = dailyLimit;
    }

    @GetMapping("/v1/reports/team")
    Map<String, Boolean> status() {
        return Map.of("available", generator.configured());
    }

    @PostMapping(path = "/v1/reports/team", consumes = "application/json")
    TeamReportGenerator.Report generate(HttpServletRequest request) throws IOException {
        if (!generator.configured()) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE);
        byte[] body = request.getInputStream().readNBytes(MAX_BODY + 1);
        if (body.length > MAX_BODY) throw new ResponseStatusException(HttpStatus.CONTENT_TOO_LARGE);
        JsonNode input;
        try {
            input = json.readTree(body);
        } catch (RuntimeException invalid) {
            throw bad();
        }
        if (input == null || !input.isObject()) throw bad();
        String locale = field(input, "locale", 5);
        String format = field(input, "mode", 3);
        if (!Set.of("en", "pt-BR").contains(locale) ||
            !Set.of("1x1", "3x3", "5x5").contains(format)) throw bad();

        var roster = input.path("players");
        if (!roster.isArray() || roster.isEmpty() || roster.size() > 250) throw bad();
        var players = new ArrayList<Map<String, Object>>();
        var totals = new LinkedHashMap<String, Integer>();
        for (var player : roster) {
            var stats = new LinkedHashMap<String, Integer>();
            for (String metric : SyncController.METRICS) {
                int value = number(player.path("stats").path(metric));
                stats.put(metric, value);
                totals.merge(metric, value, Integer::sum);
            }
            players.add(Map.of("jersey", field(player, "jersey", 20), "stats", stats));
        }
        Map<String, Object> data = Map.of(
            "mode", format,
            "teamScore", number(input.path("teamScore")),
            "opponentScore", number(input.path("opponentScore")),
            "teamTotals", totals,
            "players", players
        );
        reserve(request.getRemoteAddr());
        return generator.generate(locale, data);
    }

    private synchronized void reserve(String address) {
        var today = LocalDate.now(ZoneOffset.UTC);
        if (!today.equals(quotaDate)) {
            addressCounts.clear();
            dailyCount = 0;
            quotaDate = today;
        }
        int count = addressCounts.getOrDefault(address, 0);
        if (dailyCount >= dailyLimit || count >= 10) {
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS);
        }
        dailyCount++;
        addressCounts.put(address, count + 1);
    }

    private static String field(JsonNode node, String key, int max) {
        var value = node.path(key);
        if (!value.isTextual() || value.asText().isBlank() || value.asText().length() > max) throw bad();
        return value.asText();
    }

    private static int number(JsonNode value) {
        if (!value.isIntegralNumber() || !value.canConvertToInt() ||
            value.intValue() < 0 || value.intValue() > 172800) throw bad();
        return value.intValue();
    }

    private static ResponseStatusException bad() {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST);
    }
}
