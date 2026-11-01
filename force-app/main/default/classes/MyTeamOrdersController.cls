public with sharing class MyTeamOrdersController {

    // Returns the total amount of the 'Activated' orders of the given account
    @AuraEnabled(cacheable=true)
    public static Decimal getSumOrdersByAccount(Id accountId) {
        AggregateResult groupedResults = [
            SELECT SUM(TotalAmount) total
            FROM Order
            WHERE AccountId = :accountId AND Status = 'Activated'
        ];
        Decimal total = (Decimal) groupedResults.get('total');
        return total == null ? 0 : total;
    }
}
