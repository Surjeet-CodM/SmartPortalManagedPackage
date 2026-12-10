/**
 * @description REST API endpoint to give monthly Attendance.
 * @createdDate - 17/06/2026
 * @createdBy - Abhay
 * @LastModifiedDate - 
 * @LastModifiedBy - 
 */
@RestResource(urlMapping='/monthlyAttendanceAPI/*')
global class monthlyAttendanceAPI {

	@HttpPost
	global static void provideMonthlyAttendance() {

		/**
 		* @description Mapping Request Body 
		*/
		String req = RestContext.request.requestBody.toString();
		Map<String,Object> reqData = (Map<String,Object>)JSON.deserializeUntyped(req);

		
		/**
 		* @description Checks on the data in request body for Data format Validations
		*/
		if(String.isBlank((String)reqData.get('Month')) || String.isBlank((String)reqData.get('Year')) || String.isBlank((String)reqData.get('employeeId'))){RestContext.response.responseBody = Blob.Valueof(JSON.serialize('Provided Data contains Null Values or is Empty')) ; return;}
		if(!((String)reqData.get('employeeId')).isAlphanumeric() || ((String)reqData.get('employeeId')).length() != 18){RestContext.response.responseBody = Blob.Valueof(JSON.serialize('Employee Id should not contain Spaces and be 18 characters long')) ; return;}
		if(!((String)reqData.get('Month')).isNumeric() || Integer.valueOf((String)reqData.get('Month')) <= 0 || Integer.valueOf((String)reqData.get('Month')) > 12){RestContext.response.responseBody = Blob.Valueof(JSON.serialize('Please provide a Valid Month in Digits only format no Spaces')) ; return;}
		if(!((String)reqData.get('Year')).isNumeric() || Integer.valueOf((String)reqData.get('Year')) < 2000 || Integer.valueOf((String)reqData.get('Year')) > Date.today().year()){RestContext.response.responseBody = Blob.Valueof(JSON.serialize('Please provide a Valid Year in Digits only format no Spaces')) ; return;}


		/**
 		* @description Type Casting Object type to Integer and Strings
		*/
		Id empId = (Id)reqData.get('employeeId');
		Integer requiredMonth = Integer.valueOf((String)reqData.get('Month'));
		Integer requiredYear = Integer.valueOf((String)reqData.get('Year'));


		/**
 		* @description Checking Whether an Employee exists for the provided Employee ID 
		*/
		List<Contact> requestingEmployee = [SELECT Id,Name FROM Contact WHERE Id =: empId LIMIT 1];
		if(requestingEmployee == null || requestingEmployee.isEmpty() ){RestContext.response.responseBody = Blob.Valueof(JSON.serialize('No such Employee with Id ' + empId + ' Exists')) ; return;}

		
		/**
 		* @description Creating Data for Response
		*/
		Map<Date,String> fullAttendance = new Map<Date,String>();
		fullAttendance = monthlyAttendanceService.attendanceMapping(empId, requiredMonth,requiredYear);

		
		/**
 		* @description Mapping Response Body 
		*/
		if(fullAttendance == null || fullAttendance.isEmpty()){

			RestContext.response.responseBody = Blob.Valueof(JSON.serialize('No Data Exists or was Fetched')) ;
			
		}else{

			RestContext.response.responseBody = Blob.Valueof(JSON.serialize(fullAttendance));
		}
	}
}