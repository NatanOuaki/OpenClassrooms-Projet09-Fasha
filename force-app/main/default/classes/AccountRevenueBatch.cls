/**
 * Recomputes the revenue of every account that has 'Activated' orders.
 * Meant for data migrations: run it on demand, not on a weekly schedule, because
 * product price updates never change the amount of finalized orders.
 */
public with sharing class AccountRevenueBatch implements Database.Batchable<SObject> {

    public static final Integer DEFAULT_CHUNK_SIZE = 200;

    public Database.QueryLocator start(Database.BatchableContext context) {
        return Database.getQueryLocator([
            SELECT Id
            FROM Account
            WHERE Id IN (SELECT AccountId FROM Order WHERE Status = :OrderService.STATUS_ACTIVATED)
        ]);
    }

    public void execute(Database.BatchableContext context, List<Account> accounts) {
        AccountRevenueService.updateRevenue(new Map<Id, Account>(accounts).keySet());
    }

    public void finish(Database.BatchableContext context) {
        // Nothing to do after the last chunk
    }
}
