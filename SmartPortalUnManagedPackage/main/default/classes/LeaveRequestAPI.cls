/**
 * @description REST API endpoint to give Leave request.
 * @createdDate - 22/05/2026
 * @createdBy - Avantika Dataulia
 * @LastModifiedDate - 
 * @LastModifiedBy - 
 */
 @RestREsource(urlMapping = '/LeaveRequestAPI/*')
global with sharing class LeaveRequestAPI {
    /**
     * @description Handles HTTP POST requests for Leave request.
     *              Reads the request body, determines the action type, validates mandatory fields,
     *              calls the appropriate service method, and writes the JSON response.
     */
    @HttpPost
    global static LeaveRequestWrapper.LeaveResponse LeaveRequest(){

            RestRequest req = RestContext.request;
            String body = req.requestBody.toString();

            LeaveRequestWrapper.LeaveRequest requestData = (LeaveRequestWrapper.LeaveRequest)JSON.deserialize(body,LeaveRequestWrapper.LeaveRequest.class);
            LeaveRequestWrapper.LeaveResponse res = LeaveRequestService.createLeaveRequest(requestData);
        
        	//integration logs
        	String stringReq = req.httpMethod + req.requestURI + req.requestBody.toString();
            String stringRes = res.toString();
        	EventLogger.integrationLog(stringReq, stringRes, 'LeaveRequestAPI', 'LeaveRequest');
			
				return res;   
        }
}