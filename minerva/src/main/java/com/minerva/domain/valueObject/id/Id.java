package com.minerva.domain.valueObject.id;

import com.minerva.domain.entities.auditEvent.Attribute;
import com.minerva.domain.entities.auditEvent.Auditable;
import com.minerva.domain.entities.auditEvent.StringAttribute;
import com.minerva.domain.exceptions.NullValueException;
import com.minerva.domain.valueObject.ValueObject;

import java.util.Set;

public abstract class Id<I> extends ValueObject<I> implements Auditable {
    protected Id(I value) throws NullValueException {
        super(value);
    }

    public I getIdValue() {
        return getValue();
    }

    public String getIdValueAsString() {
        return getValue().toString(); // Nunca es null porque ValueObject ya lo validó
    }

    public String getIdName() {
        return getClassName(); // Devuelve "ProductId", "UserId", etc.
    }


    @Override
    public String getAuditSubjectName() {
        return getClassName(); // Devuelve "ProductId", "UserId", etc.
    }

    @Override
    public Id<?> getAuditSubjectId() {
        return this;
    }

    @Override
    public Set<Attribute<?>> getAuditData() {
        return Set.of(
                new StringAttribute(getAuditSubjectId())
        );
    }
}
