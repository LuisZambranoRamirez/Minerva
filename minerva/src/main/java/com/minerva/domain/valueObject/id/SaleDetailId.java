package com.minerva.domain.valueObject.id;

import com.minerva.domain.exceptions.NullValueException;
import com.minerva.domain.exceptions.UnexpectedDomainException;

import java.util.UUID;

public final class SaleDetailId extends Id<UUID> {

    public SaleDetailId(UUID value) throws NullValueException {
        super(value);
    }

    public static SaleDetailId generate() {
        try {
            return new SaleDetailId(UUID.randomUUID());
        } catch (NullValueException e) {
            throw new UnexpectedDomainException(
                    "Error al generar el ID de detalle de venta: " + e.getMessage(),
                    e
            );
        }
    }

}
