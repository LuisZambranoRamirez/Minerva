package com.minerva.domain.valueObject.id;

import java.util.UUID;

import com.minerva.domain.exceptions.NullValueException;
import com.minerva.domain.exceptions.UnexpectedDomainException;

public final class StockEntryId extends Id<UUID> {

    public StockEntryId(UUID value) throws NullValueException {
        super(value);
    }

    public static StockEntryId generate() {
        try {
            return new StockEntryId(UUID.randomUUID());
        } catch (NullValueException e) {
            throw new UnexpectedDomainException(
                    "Error al generar el ID de entrada de stock: " + e.getMessage(),
                    e
            );
        }
    }

}
