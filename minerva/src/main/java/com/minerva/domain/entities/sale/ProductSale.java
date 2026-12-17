package com.minerva.domain.entities.sale;

import com.minerva.domain.valueObject.Money;
import com.minerva.domain.valueObject.id.ProductId;

public interface ProductSale {
    ProductId getId();
    Money getCost();
    Money getPrice();
}
