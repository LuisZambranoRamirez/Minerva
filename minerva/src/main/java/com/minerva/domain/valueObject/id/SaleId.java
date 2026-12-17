package com.minerva.domain.valueObject.id;

import com.minerva.domain.exceptions.NullValueException;
import com.minerva.domain.exceptions.UnexpectedDomainException;

import java.util.UUID;

public final class SaleId extends Id<UUID> {

    public SaleId(UUID value) throws NullValueException {
        super(value);
    }

    public static SaleId generate() {
        try {
            return new SaleId(UUID.randomUUID());
        } catch (NullValueException e) {
            throw new UnexpectedDomainException(
                    "Error al generar el ID de venta: " + e.getMessage(),
                    e
            );
        }
    }

}
