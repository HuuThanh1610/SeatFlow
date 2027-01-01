package com.seatflow.platform.security;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.Jwt;

class RealmRoleConverterTest {

    @Test
    void mapsPlatformRealmRoles() {
        Jwt jwt = Jwt.withTokenValue("token")
                .header("alg", "none")
                .subject("user")
                .claim("realm_access", Map.of("roles", List.of("ATTENDEE", "offline_access")))
                .build();

        var authentication = new RealmRoleConverter().convert(jwt);

        assertThat(authentication.getAuthorities())
                .extracting(Object::toString)
                .contains("ROLE_ATTENDEE")
                .doesNotContain("ROLE_offline_access");
    }
}
