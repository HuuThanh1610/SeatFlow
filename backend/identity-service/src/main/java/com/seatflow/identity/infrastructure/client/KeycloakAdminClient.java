package com.seatflow.identity.infrastructure.client;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.seatflow.identity.application.port.out.RealmRoleAdminPort;
import com.seatflow.identity.domain.exception.InvalidProfileException;
import com.seatflow.identity.domain.model.PlatformRole;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.web.client.RestClient;

@Component
public class KeycloakAdminClient implements RealmRoleAdminPort {

    private final RestClient restClient;
    private final String tokenUrl;
    private final String adminBase;
    private final String adminUsername;
    private final String adminPassword;

    public KeycloakAdminClient(
            @Value("${seatflow.keycloak.base-url:http://localhost:8180}") String baseUrl,
            @Value("${seatflow.keycloak.realm:seatflow}") String realm,
            @Value("${seatflow.keycloak.admin-username:admin}") String adminUsername,
            @Value("${seatflow.keycloak.admin-password:admin_local_only}") String adminPassword) {
        this.restClient = RestClient.create();
        this.tokenUrl = baseUrl + "/realms/master/protocol/openid-connect/token";
        this.adminBase = baseUrl + "/admin/realms/" + realm;
        this.adminUsername = adminUsername;
        this.adminPassword = adminPassword;
    }

    @Override
    public Set<PlatformRole> replaceRoles(UUID userId, Set<PlatformRole> roles) {
        String accessToken = adminToken();
        List<RoleRepresentation> current = realmRoles(accessToken, userId);
        List<RoleRepresentation> managedCurrent = current.stream()
                .filter(role -> isPlatformRole(role.name()))
                .toList();
        if (!managedCurrent.isEmpty()) {
            restClient.method(org.springframework.http.HttpMethod.DELETE)
                    .uri(adminBase + "/users/{id}/role-mappings/realm", userId)
                    .headers(headers -> headers.setBearerAuth(accessToken))
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(managedCurrent)
                    .retrieve()
                    .toBodilessEntity();
        }
        List<RoleRepresentation> desired = roles.stream()
                .map(role -> realmRole(accessToken, role.name()))
                .toList();
        restClient.post()
                .uri(adminBase + "/users/{id}/role-mappings/realm", userId)
                .headers(headers -> headers.setBearerAuth(accessToken))
                .contentType(MediaType.APPLICATION_JSON)
                .body(desired)
                .retrieve()
                .toBodilessEntity();
        return EnumSet.copyOf(roles);
    }

    private String adminToken() {
        LinkedMultiValueMap<String, String> form = new LinkedMultiValueMap<>();
        form.add("grant_type", "password");
        form.add("client_id", "admin-cli");
        form.add("username", adminUsername);
        form.add("password", adminPassword);
        TokenResponse token = restClient.post()
                .uri(tokenUrl)
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(form)
                .retrieve()
                .body(TokenResponse.class);
        if (token == null || token.accessToken() == null) {
            throw new InvalidProfileException("Keycloak admin token request failed");
        }
        return token.accessToken();
    }

    private List<RoleRepresentation> realmRoles(String accessToken, UUID userId) {
        RoleRepresentation[] roles = restClient.get()
                .uri(adminBase + "/users/{id}/role-mappings/realm", userId)
                .headers(headers -> headers.setBearerAuth(accessToken))
                .retrieve()
                .body(RoleRepresentation[].class);
        if (roles == null) {
            return List.of();
        }
        return Arrays.asList(roles);
    }

    private RoleRepresentation realmRole(String accessToken, String roleName) {
        RoleRepresentation role = restClient.get()
                .uri(adminBase + "/roles/{name}", roleName)
                .headers(headers -> headers.setBearerAuth(accessToken))
                .retrieve()
                .body(RoleRepresentation.class);
        if (role == null) {
            throw new InvalidProfileException("Unknown realm role " + roleName);
        }
        return role;
    }

    private static boolean isPlatformRole(String name) {
        return Arrays.stream(PlatformRole.values()).map(Enum::name).collect(Collectors.toSet()).contains(name);
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    private record TokenResponse(String access_token) {
        String accessToken() {
            return access_token;
        }
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    private record RoleRepresentation(String id, String name, String description, Boolean composite, Boolean clientRole, String containerId) {
    }
}
