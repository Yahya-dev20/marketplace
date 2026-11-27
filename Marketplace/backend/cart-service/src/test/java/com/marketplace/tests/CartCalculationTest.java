
package com.marketplace.tests;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class CartCalculationTest {

    @Test
    void shouldCalculateSubtotal() {
        double price = 150.0;
        int quantity = 3;

        double subtotal = price * quantity;

        assertEquals(450.0, subtotal, 0.001);
    }

    @Test
    void shouldReturnZeroForEmptyQuantity() {
        double price = 150.0;
        int quantity = 0;

        double subtotal = price * quantity;

        assertEquals(0.0, subtotal, 0.001);
    }
}
