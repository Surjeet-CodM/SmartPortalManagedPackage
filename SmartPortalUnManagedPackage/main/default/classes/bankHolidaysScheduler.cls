/**
 * @description Schedulable implementing class to schedule calendarificCallouts class functionality
 * @createdDate - 29/06/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public with sharing class bankHolidaysScheduler implements Schedulable {
    
    public void execute(SchedulableContext sc){
        
        calendarificCallouts.getHolidays();
        
    }
    
}