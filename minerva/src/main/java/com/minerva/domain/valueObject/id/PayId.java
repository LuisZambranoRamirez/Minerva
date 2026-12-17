package com.minerva.domain.valueObject.id;

import java.util.UUID;

import com.minerva.domain.exceptions.UnexpectedDomainException;
import com.minerva.domain.exceptions.NullValueException;

public final class PayId extends Id<UUID> {

    public PayId(UUID value) throws NullValueException {
        super(value);
    }

    public static PayId generate() {
        try {
            return new PayId(UUID.randomUUID());
        } catch (NullValueException e) {
            throw new UnexpectedDomainException(
                    "Error al generar el ID de pago: " + e.getMessage(),
                    e
            );
        }
    }

}
