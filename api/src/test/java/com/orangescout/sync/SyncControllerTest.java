package com.orangescout.sync;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.*;

import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.json.JsonMapper;

class SyncControllerTest {
    private final JsonMapper json = JsonMapper.builder().build();
    private final StatisticsSink sink = mock(StatisticsSink.class);
    private final CityResolver city = new CityResolver(json, "", "OrangeScout/test");
    private final SyncController controller = new SyncController(sink, city, json);

    @Test
    void returnsAcknowledgmentAndWhitelistsFields() throws Exception {
        when(sink.configured()).thenReturn(true);
        var payload = fixture();
        assertThat(controller.upload(request(payload)).get("accepted"))
            .isEqualTo(List.of(payload.get("id")));
        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<StatisticsSink.Row>> rows = ArgumentCaptor.forClass(List.class);
        verify(sink).insert(rows.capture());
        var row = rows.getValue().get(0);
        assertThat(row.city()).isEqualTo("Natal");
        assertThat(row.mode()).isEqualTo("1x1");
        assertThat(row.players()).hasSize(3);
        assertThat(row.players().get(0)).doesNotContainKey("private_name");
    }

    @Test
    void invalidInputAndMissingConfigurationDoNotWrite() {
        var payload = fixture();
        payload.put("mode", "99x99");
        assertThatThrownBy(() -> controller.upload(request(payload)))
            .isInstanceOfSatisfying(ResponseStatusException.class,
                error -> assertThat(error.getStatusCode().value()).isEqualTo(400));
        assertThatThrownBy(() -> controller.upload(request(fixture())))
            .isInstanceOfSatisfying(ResponseStatusException.class,
                error -> assertThat(error.getStatusCode().value()).isEqualTo(503));
        verify(sink, never()).insert(anyList());
    }

    private MockHttpServletRequest request(Map<String, Object> payload) {
        var request = new MockHttpServletRequest("POST", "/v1/matches");
        request.setContent(json.writeValueAsString(Map.of("matches", List.of(payload)))
            .getBytes(StandardCharsets.UTF_8));
        return request;
    }

    private Map<String, Object> fixture() {
        var player = new LinkedHashMap<String, Object>();
        SyncController.METRICS.forEach(metric -> player.put(metric, 0));
        player.put("side", 1);
        player.put("private_name", "Local only");
        var opponent = new LinkedHashMap<>(player);
        opponent.put("side", 2);
        return new LinkedHashMap<>(Map.of(
            "id", "1234567890abcdef1234567890abcdef", "date", "2026-12-06",
            "mode", "1 × 1", "scores", List.of(0, 0),
            "players", List.of(player, player, opponent),
            "location", Map.of("city", " Natal ", "latitude", -5.79, "longitude", -35.21)
        ));
    }
}
