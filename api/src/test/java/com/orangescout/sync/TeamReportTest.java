package com.orangescout.sync;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.json.JsonMapper;

class TeamReportTest {
    private final JsonMapper json = JsonMapper.builder().build();

    @Test
    @SuppressWarnings("unchecked")
    void acceptsRosterAndReturnsStructuredOpenAiResponse() throws Exception {
        var client = mock(HttpClient.class);
        HttpResponse<String> upstream = mock(HttpResponse.class);
        when(client.send(any(HttpRequest.class), any(HttpResponse.BodyHandler.class))).thenReturn(upstream);
        when(upstream.statusCode()).thenReturn(200);
        var report = new TeamReportGenerator.Report(
            "A equipe venceu por 21 a 18.", List.of("Boa produção ofensiva."),
            List.of("Reduzir perdas."), List.of("Camisa 7 se destacou."), List.of("Treinar passes.")
        );
        when(upstream.body()).thenReturn(json.writeValueAsString(Map.of(
            "status", "completed", "output", List.of(
                Map.of("type", "reasoning"),
                Map.of("type", "message", "content", List.of(
                    Map.of("type", "output_text", "text", json.writeValueAsString(report))
                ))
            )
        )));
        var generator = new TeamReportGenerator(json, "test-key", "gpt-4.1-mini", client);
        var controller = new TeamReportController(json, generator, 1);
        assertThat(controller.generate(request(fixture()))).isEqualTo(report);
        var captured = ArgumentCaptor.forClass(HttpRequest.class);
        verify(client).send(captured.capture(), any());
        assertThat(captured.getValue().uri().toString()).isEqualTo("https://api.openai.com/v1/responses");
        assertThat(captured.getValue().headers().firstValue("Authorization")).contains("Bearer test-key");
        assertThatThrownBy(() -> controller.generate(request(fixture())))
            .isInstanceOfSatisfying(ResponseStatusException.class,
                error -> assertThat(error.getStatusCode().value()).isEqualTo(429));
    }

    @Test
    void invalidStatsDoNotConsumeQuotaOrCallProvider() {
        var generator = mock(TeamReportGenerator.class);
        when(generator.configured()).thenReturn(true);
        var controller = new TeamReportController(json, generator, 1);
        var invalid = new LinkedHashMap<>(fixture());
        invalid.put("players", List.of(Map.of("jersey", "7", "stats", Map.of())));
        assertThatThrownBy(() -> controller.generate(request(invalid)))
            .isInstanceOfSatisfying(ResponseStatusException.class,
                error -> assertThat(error.getStatusCode().value()).isEqualTo(400));
        verify(generator, never()).generate(any(), any());
    }

    private Map<String, Object> fixture() {
        var metrics = new LinkedHashMap<String, Integer>();
        SyncController.METRICS.forEach(metric -> metrics.put(metric, 0));
        return Map.of(
            "locale", "pt-BR", "mode", "3x3", "teamScore", 21, "opponentScore", 18,
            "players", List.of(Map.of("jersey", "7", "stats", metrics))
        );
    }

    private MockHttpServletRequest request(Map<String, Object> payload) {
        var request = new MockHttpServletRequest("POST", "/v1/reports/team");
        request.setContent(json.writeValueAsBytes(payload));
        return request;
    }
}
