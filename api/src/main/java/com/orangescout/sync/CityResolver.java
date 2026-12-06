package com.orangescout.sync;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.util.UriComponentsBuilder;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@Component
class CityResolver {
    private final String url;
    private final String userAgent;
    private final JsonMapper json;
    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(1)).build();

    CityResolver(JsonMapper json, @Value("${orange.geocoder-url}") String url,
                 @Value("${orange.geocoder-agent}") String userAgent) {
        this.url = url;
        this.userAgent = userAgent;
        this.json = json;
        if (!url.isBlank() && !"https".equals(URI.create(url).getScheme())) {
            throw new IllegalArgumentException("GEOCODER_URL deve ser HTTPS");
        }
    }

    String resolve(JsonNode location) {
        String deviceCity = clean(location.path("city").asText(""));
        if (deviceCity != null || url.isBlank()) return deviceCity;
        JsonNode lat = location.path("latitude");
        JsonNode lon = location.path("longitude");
        if (!lat.isNumber() || !lon.isNumber() || Math.abs(lat.asDouble()) > 90
            || Math.abs(lon.asDouble()) > 180) return null;
        try {
            URI uri = UriComponentsBuilder.fromUriString(url)
                .queryParam("format", "jsonv2").queryParam("zoom", 10)
                .queryParam("lat", Math.round(lat.asDouble() * 100) / 100.0)
                .queryParam("lon", Math.round(lon.asDouble() * 100) / 100.0)
                .build().toUri();
            var request = HttpRequest.newBuilder(uri).timeout(Duration.ofMillis(1200))
                .header("User-Agent", userAgent).GET().build();
            var response = client.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() == 200) {
                JsonNode address = json.readTree(response.body()).path("address");
                for (String field : List.of("city", "town", "village", "municipality")) {
                    String name = clean(address.path(field).asText(""));
                    if (name != null) return name;
                }
            }
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
        } catch (Exception unavailable) {
            // A location lookup is optional and never rejects a match.
        }
        return null;
    }

    private String clean(String value) {
        String normalized = value.replaceAll("[\\p{Cntrl}]", "").strip();
        return normalized.isEmpty() || normalized.length() > 120 ? null : normalized;
    }
}
