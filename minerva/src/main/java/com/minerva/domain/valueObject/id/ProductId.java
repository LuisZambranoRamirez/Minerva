package com.minerva.domain.valueObject.id;

import com.minerva.domain.exceptions.NullValueException;
import com.minerva.domain.exceptions.UnexpectedDomainException;

import java.util.UUID;

public final class ProductId extends Id<UUID> {

    public ProductId(UUID value) throws NullValueException {
        if (value == null) throw new NullValueException("El productId no puede ser nulo");
        super(value);
    }

    public static ProductId generate() {
        try {
            return new ProductId(UUID.randomUUID());
        } catch (NullValueException e) {
            throw new UnexpectedDomainException(
                    "Error al generar el ID de product: " + e.getMessage(),
                    e
            );
        }
    }

}
