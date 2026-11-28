package com.minerva.infrastructure.rest.config.filter;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.MDC;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.UUID;
import java.util.regex.Pattern;

@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class CorrelationIdFilter extends OncePerRequestFilter {
    public static final String HEADER_NAME = "X-Request-ID";
    public static final String MDC_KEY = "requestId";
    private static final Pattern SAFE_REQUEST_ID = Pattern.compile("[A-Za-z0-9._-]{8,100}");

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain
    ) throws ServletException, IOException {
        String requestId = acceptedRequestId(request.getHeader(HEADER_NAME));
        response.setHeader(HEADER_NAME, requestId);

        try (MDC.MDCCloseable ignoredRequestId = MDC.putCloseable(MDC_KEY, requestId);
             MDC.MDCCloseable ignoredMethod = MDC.putCloseable("httpMethod", request.getMethod());
             MDC.MDCCloseable ignoredPath = MDC.putCloseable("httpPath", request.getRequestURI())) {
            filterChain.doFilter(request, response);
        }
    }

    static String acceptedRequestId(String candidate) {
        if (candidate != null && SAFE_REQUEST_ID.matcher(candidate).matches()) {
            return candidate;
        }
        return UUID.randomUUID().toString();
    }
}
