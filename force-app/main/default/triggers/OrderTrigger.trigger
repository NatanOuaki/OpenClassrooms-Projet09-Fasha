trigger OrderTrigger on Order (before update, after update) {

    if (Trigger.isBefore) {
        OrderTriggerHandler.handleBeforeUpdate(Trigger.new);
    } else {
        OrderTriggerHandler.handleAfterUpdate(Trigger.new, Trigger.oldMap);
    }
}
