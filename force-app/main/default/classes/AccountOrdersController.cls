/**
 * Apex controller of the accountOrdersTotal Lightning Web Component.
 */
public with sharing class AccountOrdersController {

    private static final String TOTAL_ALIAS = 'total';

    @AuraEnabled(cacheable=true)
    public static Decimal getActivatedOrdersTotal(Id accountId) {
        AggregateResult result = [
            SELECT SUM(TotalAmount) total
            FROM Order
            WHERE AccountId = :accountId AND Status = :OrderService.STATUS_ACTIVATED
            WITH USER_MODE
        ];
        Decimal total = (Decimal) result.get(TOTAL_ALIAS);
        return total == null ? 0 : total;
    }
}
