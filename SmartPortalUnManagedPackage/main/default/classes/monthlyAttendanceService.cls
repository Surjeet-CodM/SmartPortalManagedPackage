/**
 * @description Service class for monthly Attendance.
 * @createdDate - 17/06/2026
 * @createdBy - Abhay
 * @LastModifiedDate - 
 * @LastModifiedBy - 
 */

public class monthlyAttendanceService {

	/**
 	* @description: Method used for creating monthly attendance map
	* @param: ID of an Employee, Integer value of the month for which the attendance is required, Integer value of the year for which the attendance is required
	* @return: Map that contains the dates of a month as Keys, Status on that date as Values  
	*/
	public static Map<Date,String> attendanceMapping(Id empId, Integer requiredMonth, Integer requiredYear) {
		

		Map<Date,String> attendanceMapped = new Map<Date,String>();

		List<Attendance_Log__c>  monthlyLogs = [SELECT Id,Date__c,Status__c
												FROM Attendance_Log__c
												WHERE CALENDAR_MONTH(Date__c) =: requiredMonth 
												AND CALENDAR_YEAR(Date__c) =: requiredYear
												AND Employee__c =: empId
												];

		for(Attendance_Log__c eachLog : monthlyLogs){
			attendanceMapped.put(eachLog.Date__c,eachLog.Status__c);
		}


		List<Leave_Request__c> allLeaves = [SELECT Id,Start_Date__c, End_Date__c,Number_of_Days__c 
											FROM Leave_Request__c 
											WHERE Status__c = 'Approved' 
											AND Employee__c =: empId 
											AND CALENDAR_MONTH(Start_Date__c) =: requiredMonth 
											AND CALENDAR_YEAR(Start_Date__c) =: requiredYear 
											];	

		for(Leave_Request__c eachLeave : allLeaves){

			Integer noOfLeaves = eachLeave.Start_Date__c.daysBetween(eachLeave.End_Date__c) ;

			for(Integer i=0; i<=noOfLeaves; i++){

				attendanceMapped.put(eachLeave.Start_Date__c.addDays(i),'On Leave');

			}
		}
		return attendanceMapped;
	}

}