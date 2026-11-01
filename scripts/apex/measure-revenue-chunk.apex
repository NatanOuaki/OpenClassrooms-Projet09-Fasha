// Compares one chunk of 50 accounts: one query and one update per account (the original
// pattern) against AccountRevenueService. All the data is rolled back at the end.
Savepoint savepoint = Database.setSavepoint();
List<Account> accounts = [
    SELECT Id FROM Account WHERE Id IN (SELECT AccountId FROM Order WHERE Status = 'Activated') LIMIT 50
];

Integer queriesBefore = Limits.getQueries();
Integer dmlBefore = Limits.getDmlStatements();
Integer cpuBefore = Limits.getCpuTime();
for (Account account : accounts) {
    AggregateResult result = [SELECT SUM(TotalAmount) total FROM Order WHERE AccountId = :account.Id AND Status = 'Activated'];
    account.Chiffre_d_affaire__c = (Decimal) result.get('total');
    update account;
}
System.debug('MEASURE|perAccount|soql=' + (Limits.getQueries() - queriesBefore)
    + '|dml=' + (Limits.getDmlStatements() - dmlBefore) + '|cpu=' + (Limits.getCpuTime() - cpuBefore));

queriesBefore = Limits.getQueries();
dmlBefore = Limits.getDmlStatements();
cpuBefore = Limits.getCpuTime();
AccountRevenueService.updateRevenue(new Map<Id, Account>(accounts).keySet());
System.debug('MEASURE|service|soql=' + (Limits.getQueries() - queriesBefore)
    + '|dml=' + (Limits.getDmlStatements() - dmlBefore) + '|cpu=' + (Limits.getCpuTime() - cpuBefore));

Database.rollback(savepoint);
