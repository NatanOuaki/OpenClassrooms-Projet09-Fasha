public with sharing class AccountRevenueBatch implements Database.Batchable<SObject> {

    public Database.QueryLocator start(Database.BatchableContext context) {
        // TODO step 4: query only the accounts with at least one 'Activated' order
        return Database.getQueryLocator('SELECT Id FROM Account');
    }

    public void execute(Database.BatchableContext context, List<Account> accounts) {
        // TODO step 4: call AccountRevenueService
    }

    public void finish(Database.BatchableContext context) {
        // Nothing to do after the last chunk
    }
}
