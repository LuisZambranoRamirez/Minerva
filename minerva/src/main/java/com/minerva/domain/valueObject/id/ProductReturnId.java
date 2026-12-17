package com.minerva.domain.valueObject.id;

import java.util.UUID;

import com.minerva.domain.exceptions.NullValueException;
import com.minerva.domain.exceptions.UnexpectedDomainException;

public final class ProductReturnId extends Id<UUID> {

    public ProductReturnId(UUID value) throws NullValueException {
        super(value);
    }

    public static ProductReturnId generate() {
        try {
            return new ProductReturnId(UUID.randomUUID());
        } catch (NullValueException e) {
            throw new UnexpectedDomainException(
                    "Error al generar el ID de devolución de producto: " + e.getMessage(),
                    e
            );
        }
    }

}
