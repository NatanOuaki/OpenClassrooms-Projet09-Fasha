trigger UpdateAccountCA on Order (after update) {

    // Only orders whose status moved to or from 'Activated' change the account revenue
    Set<Id> accountIds = new Set<Id>();
    for (Order currentOrder : Trigger.new) {
        Order previousOrder = Trigger.oldMap.get(currentOrder.Id);
        Boolean isActivatedNow = currentOrder.Status == 'Activated';
        Boolean wasActivated = previousOrder.Status == 'Activated';
        if (isActivatedNow != wasActivated && currentOrder.AccountId != null) {
            accountIds.add(currentOrder.AccountId);
        }
    }

    if (accountIds.isEmpty()) {
        return;
    }

    // One aggregate query and one DML for the whole batch (no SOQL/DML inside the loop)
    Map<Id, Account> accountsToUpdate = new Map<Id, Account>();
    for (Id accountId : accountIds) {
        accountsToUpdate.put(accountId, new Account(Id = accountId, Chiffre_d_affaire__c = 0));
    }
    for (AggregateResult result : [
        SELECT AccountId, SUM(TotalAmount) total
        FROM Order
        WHERE AccountId IN :accountIds AND Status = 'Activated'
        GROUP BY AccountId
    ]) {
        accountsToUpdate.get((Id) result.get('AccountId')).Chiffre_d_affaire__c = (Decimal) result.get('total');
    }
    update accountsToUpdate.values();
}
