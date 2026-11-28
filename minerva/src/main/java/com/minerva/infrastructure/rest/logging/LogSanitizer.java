package com.minerva.infrastructure.rest.logging;

import java.util.regex.Pattern;

public final class LogSanitizer {
    private static final int MAX_LENGTH = 500;
    private static final Pattern BEARER = Pattern.compile("(?i)(bearer\\s+)[^\\s,;]+", Pattern.CASE_INSENSITIVE);
    private static final Pattern SECRET_FIELD = Pattern.compile(
            "(?i)(password|secret|token|authorization|api[-_]?key)(\\s*[:=]\\s*)[^\\s,;]+"
    );
    private static final Pattern POSTGRES_URI = Pattern.compile("(?i)(postgres(?:ql)?://[^:/\\s]+:)[^@\\s]+(@)");

    private LogSanitizer() {
    }

    public static String sanitize(String value) {
        if (value == null || value.isBlank()) return "not-available";
        String singleLine = value.replace('\r', ' ').replace('\n', ' ').replace('\t', ' ');
        String sanitized = BEARER.matcher(singleLine).replaceAll("$1[REDACTED]");
        sanitized = SECRET_FIELD.matcher(sanitized).replaceAll("$1$2[REDACTED]");
        sanitized = POSTGRES_URI.matcher(sanitized).replaceAll("$1[REDACTED]$2");
        return sanitized.length() <= MAX_LENGTH ? sanitized : sanitized.substring(0, MAX_LENGTH) + "...";
    }
}
