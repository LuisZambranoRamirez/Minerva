package com.minerva.domain.valueObject.id;

import com.minerva.domain.exceptions.NullValueException;
import com.minerva.domain.exceptions.UnexpectedDomainException;

import java.util.UUID;

public final class CustomerId extends Id<UUID> {
    public CustomerId(UUID value) throws NullValueException {
        super(value);
    }

    public static CustomerId generate() {
        try {
            return new CustomerId(UUID.randomUUID());
        } catch (NullValueException e) {
            throw new UnexpectedDomainException(
                    "Error al generar el ID de customer: " + e.getMessage(),
                    e
            );
        }
    }

}
