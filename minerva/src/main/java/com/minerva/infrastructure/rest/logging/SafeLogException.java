package com.minerva.infrastructure.rest.logging;

import java.util.Arrays;
import java.util.Collections;
import java.util.IdentityHashMap;
import java.util.Set;

/** Preserves stack frames and cause types without copying sensitive messages. */
public final class SafeLogException {
    private static final int MAX_CAUSE_DEPTH = 8;
    private static final int MAX_FRAMES_PER_CAUSE = 100;

    private SafeLogException() {
    }

    public static Throwable from(Throwable source) {
        if (source == null) return new RuntimeException("unknown-exception");
        Set<Throwable> visited = Collections.newSetFromMap(new IdentityHashMap<>());
        return copy(source, 0, visited);
    }

    private static Throwable copy(Throwable source, int depth, Set<Throwable> visited) {
        RuntimeException safe = new RuntimeException(source.getClass().getName());
        StackTraceElement[] frames = source.getStackTrace();
        safe.setStackTrace(Arrays.copyOf(frames, Math.min(frames.length, MAX_FRAMES_PER_CAUSE)));
        if (depth < MAX_CAUSE_DEPTH && source.getCause() != null && visited.add(source)) {
            safe.initCause(copy(source.getCause(), depth + 1, visited));
        }
        return safe;
    }
}
