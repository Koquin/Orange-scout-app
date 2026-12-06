package com.orangescout.sync;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.json.JsonMapper;

@Component
class StatisticsSink {
    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(2)).build();
    private final JsonMapper json;
    private final URI destination;
    private final String key;

    StatisticsSink(JsonMapper json, @Value("${orange.supabase-url}") String url,
                   @Value("${orange.supabase-key}") String key) {
        this.json = json;
        this.key = key;
        destination = url.isBlank() ? null : URI.create(url.replaceFirst("/+$", "")
            + "/rest/v1/scout_matches?on_conflict=id");
        if (destination != null && (!"https".equals(destination.getScheme()) || destination.getHost() == null)) {
            throw new IllegalArgumentException("SUPABASE_URL deve ser HTTPS");
        }
    }

    boolean configured() {
        return destination != null && !key.isBlank();
    }

    void insert(List<Row> rows) {
        try {
            var request = HttpRequest.newBuilder(destination)
                .timeout(Duration.ofSeconds(4))
                .header("apikey", key)
                .header("Content-Type", "application/json")
                .header("Prefer", "resolution=ignore-duplicates,return=minimal")
                .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(rows)));
            if (!key.startsWith("sb_secret_")) request.header("Authorization", "Bearer " + key);
            var response = client.send(request.build(), HttpResponse.BodyHandlers.discarding());
            if (response.statusCode() >= 200 && response.statusCode() < 300) return;
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
        } catch (Exception unavailable) {
            // Never log the secret or the request body.
        }
        throw new ResponseStatusException(HttpStatus.BAD_GATEWAY);
    }

    record Row(String id, String played_on, String mode, int score_one, int score_two,
               String city, List<Map<String, Integer>> players) {}
}
