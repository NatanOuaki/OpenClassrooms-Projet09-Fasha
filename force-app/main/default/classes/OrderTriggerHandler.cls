/**
 * Dispatches the Order trigger events to the business services.
 */
public with sharing class OrderTriggerHandler {

    public static void handleBeforeUpdate(List<Order> orders) {
        OrderService.computeNetAmounts(orders);
    }

    public static void handleAfterUpdate(List<Order> orders, Map<Id, Order> previousOrders) {
        Set<Id> accountIds = OrderService.getAccountIdsWithActivationChange(orders, previousOrders);
        AccountRevenueService.updateRevenue(accountIds);
    }
}
