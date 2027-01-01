package com.seatflow.identity.interfaces.rest.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.seatflow.identity.application.port.in.ProfileUseCase;
import com.seatflow.identity.domain.model.UserProfile;
import com.seatflow.platform.security.ServletSecurityConfiguration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(ProfileController.class)
@Import(ServletSecurityConfiguration.class)
class ProfileControllerTest {

    private static final UUID USER_ID = UUID.fromString("11111111-1111-1111-1111-111111111111");

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private ProfileUseCase profiles;

    @MockitoBean
    private JwtDecoder jwtDecoder;

    @Test
    void meRequiresAuthentication() throws Exception {
        mockMvc.perform(get("/api/v1/identity/me")).andExpect(status().isUnauthorized());
    }

    @Test
    void meReturnsProfileForAuthenticatedUser() throws Exception {
        when(profiles.getOrProvision(any(), anyString(), anyString(), anyBoolean()))
                .thenReturn(new UserProfile(
                        USER_ID,
                        "attendee@seatflow.local",
                        "Seat Attendee",
                        "ACTIVE",
                        Instant.parse("2027-01-01T00:00:00Z"),
                        Instant.parse("2027-01-01T00:00:00Z"),
                        Instant.parse("2027-01-01T00:00:00Z")));

        mockMvc.perform(get("/api/v1/identity/me").with(jwt().jwt(token -> token
                        .subject(USER_ID.toString())
                        .claim("email", "attendee@seatflow.local")
                        .claim("name", "Seat Attendee")
                        .claim("email_verified", true)
                        .claim("realm_access", Map.of("roles", List.of("ATTENDEE"))))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value("attendee@seatflow.local"))
                .andExpect(jsonPath("$.roles[0]").value("ATTENDEE"));
    }
}
