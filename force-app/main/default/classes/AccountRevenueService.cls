/**
 * Computes the account revenue from the amounts of its 'Activated' orders.
 * Order amounts are stored on the order lines, so product price changes do not affect it.
 * Runs in system mode: the revenue must include every order of the account, even those
 * the current user cannot see, and be saved even if this user cannot edit the account.
 */
@SuppressWarnings('PMD.ApexCRUDViolation')
public without sharing class AccountRevenueService {

    private static final String TOTAL_ALIAS = 'total';

    public static void updateRevenue(Set<Id> accountIds) {
        if (accountIds.isEmpty()) {
            return;
        }

        Map<Id, Account> accountsToUpdate = new Map<Id, Account>();
        for (Id accountId : accountIds) {
            accountsToUpdate.put(accountId, new Account(Id = accountId, Chiffre_d_affaire__c = 0));
        }

        for (AggregateResult result : [
            SELECT AccountId, SUM(TotalAmount) total
            FROM Order
            WHERE AccountId IN :accountIds AND Status = :OrderService.STATUS_ACTIVATED
            GROUP BY AccountId
        ]) {
            Id accountId = (Id) result.get('AccountId');
            accountsToUpdate.get(accountId).Chiffre_d_affaire__c = (Decimal) result.get(TOTAL_ALIAS);
        }

        update accountsToUpdate.values();
    }
}
