package com.minerva.infrastructure.rest.config.filter;

import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Timer;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.concurrent.TimeUnit;

@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 10)
public class BusinessMetricsFilter extends OncePerRequestFilter {
    private final MeterRegistry registry;

    public BusinessMetricsFilter(MeterRegistry registry) {
        this.registry = registry;
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain
    ) throws ServletException, IOException {
        String operation = operation(request.getMethod(), request.getRequestURI());
        if (operation == null) {
            filterChain.doFilter(request, response);
            return;
        }

        long startedAt = System.nanoTime();
        try {
            filterChain.doFilter(request, response);
        } finally {
            String outcome = outcome(response.getStatus());
            registry.counter("minerva.business.operations", "operation", operation, "outcome", outcome).increment();
            Timer.builder("minerva.business.operation.duration")
                    .description("Duración de operaciones críticas de Minerva")
                    .tag("operation", operation)
                    .tag("outcome", outcome)
                    .register(registry)
                    .record(System.nanoTime() - startedAt, TimeUnit.NANOSECONDS);
        }
    }

    static String operation(String method, String path) {
        if ("POST".equals(method) && "/api/v1/customer/orders".equals(path)) return "customer_order_create";
        if ("POST".equals(method) && path.matches("/api/v1/customer/orders/[^/]+/cancel")) {
            return "customer_order_cancel";
        }
        if ("POST".equals(method) && path.matches("/api/v1/orders/[^/]+/confirm")) return "order_confirm";
        if ("POST".equals(method) && path.matches("/api/v1/orders/[^/]+/prepare")) return "order_prepare";
        if ("POST".equals(method) && path.matches("/api/v1/orders/[^/]+/dispatch")) return "order_dispatch";
        if ("POST".equals(method) && path.matches("/api/v1/orders/[^/]+/cancel")) return "order_cancel";
        if ("POST".equals(method) && path.matches("/api/v1/orders/[^/]+/deliver")) return "order_deliver";
        if ("GET".equals(method) && "/api/v1/products/inventory-movements/export".equals(path)) {
            return "inventory_report_export";
        }
        return null;
    }

    static String outcome(int status) {
        if (status >= 500) return "server_error";
        if (status >= 400) return "rejected";
        return "success";
    }
}
