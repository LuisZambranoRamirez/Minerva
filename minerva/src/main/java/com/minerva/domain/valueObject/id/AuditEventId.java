package com.minerva.domain.valueObject.id;

import java.util.UUID;

import com.minerva.domain.exceptions.NullValueException;
import com.minerva.domain.exceptions.UnexpectedDomainException;

public final class AuditEventId extends Id<UUID> {

    private AuditEventId(UUID value) throws NullValueException {
        super(value);
    }

    public static AuditEventId generate() {
        try {
            return new AuditEventId(UUID.randomUUID());
        } catch (NullValueException e) {
            throw new UnexpectedDomainException(
                    "Error al generar el ID de acción de usuario: " + e.getMessage(),
                    e
            );
        }
    }

}