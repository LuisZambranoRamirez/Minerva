package com.minerva.domain.valueObject.id;

import com.minerva.domain.exceptions.NullValueException;
import com.minerva.domain.exceptions.UnexpectedDomainException;

import java.util.UUID;

public final class SupplierId extends Id<UUID> {

    public SupplierId(UUID value) throws NullValueException {
        super(value);
    }

    public static SupplierId generate() {
        try {
            return new SupplierId(UUID.randomUUID());
        } catch (NullValueException e) {
            throw new UnexpectedDomainException(
                    "Error al generar el ID de supplier: " + e.getMessage(),
                    e
            );
        }
    }

}
