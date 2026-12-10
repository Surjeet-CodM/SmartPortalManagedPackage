/**
 * @description REST API for the Team Reviews screen (manager).
 * POST /services/apexrest/TeamReviewAPI/
 * Actions: LIST | DETAIL | SUBMIT_RATING
 */
@RestResource(urlMapping='/TeamReviewAPI/*')
global with sharing class TeamReviewAPI {

    @HttpPost
    global static void handle() {
        Object result;
        TeamReviewWrapper.SimpleResponse err = new TeamReviewWrapper.SimpleResponse();
        try {
            TeamReviewWrapper.TeamRequest req = (TeamReviewWrapper.TeamRequest) JSON.deserialize(
                RestContext.request.requestBody.toString(), TeamReviewWrapper.TeamRequest.class);

            if (String.isBlank(req.contactId)) {
                    err.message = 'Contact Id is required.';
                    result = err;
                } else {
                    Contact manager = UserDataService.getContactById(req.contactId);
                    if (manager == null) {
                        err.message = 'User not found for this Contact Id.';
                        result = err;
                } else if (manager.Status__c != 'Active') {
                    err.message = 'Only active employees can use team reviews.';
                    result = err;
                } else {
                    String action = String.isBlank(req.action) ? 'LIST' : req.action.toUpperCase();
                    if (action == 'LIST') {
                        result = TeamReviewService.buildList(manager, req.cycleName);
                    } else if (action == 'DETAIL') {
                        result = TeamReviewService.buildDetail(manager, req.recordId);
                    } else if (action == 'SUBMIT_RATING') {
                        result = TeamReviewService.submitRating(manager, req);
                    } else if (action == 'SAVE_RATING_DRAFT') {
                        result = TeamReviewService.saveRatingDraft(manager, req);
                    } else {
                        err.message = 'Unknown action: ' + action;
                        result = err;
                    }
                }
            }
        }  catch (Exception e) {
            err.success = false;
            err.message = 'Exception Thrown, Error: ' + e.getMessage() + '::Line ' + e.getLineNumber();
            result = err;
        }
        RestContext.response.addHeader('Content-Type', 'application/json');
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(result));
    }
}