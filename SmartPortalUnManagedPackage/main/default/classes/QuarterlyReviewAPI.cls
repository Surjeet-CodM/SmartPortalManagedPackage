/**
 * @description REST API endpoint to handle quarterly reviews.
 * @createdDate - 13/10/2026
 * @createdBy - Surjeet
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@RestResource(urlMapping='/QuarterlyReviewAPI/*')
global with sharing class QuarterlyReviewAPI {

    @HttpPost
    global static void handle() {
        UserDataWrapper.ReviewResponse result = process();
        RestContext.response.addHeader('Content-Type', 'application/json');
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(result, true));
    }

    private static UserDataWrapper.ReviewResponse process() {
        UserDataWrapper.ReviewResponse res = new UserDataWrapper.ReviewResponse();
        try {
            UserDataWrapper.ReviewRequest req = (UserDataWrapper.ReviewRequest) JSON.deserialize(
                RestContext.request.requestBody.toString(), UserDataWrapper.ReviewRequest.class);

            if (String.isBlank(req.contactId)) {
                res.message = 'Contact Id is required.';
                return res;
            }
            Contact c = UserDataService.getContactById(req.contactId);
            if (c == null) {
                res.message = 'User not found for this Contact Id.';
                return res;
            }

            // Manager actions
            String mAction = String.isBlank(req.action) ? '' : req.action.toUpperCase();
            if (mAction == 'MANAGER_LIST' || mAction == 'MANAGER_SUBMIT') {
                ReviewCycleResolver.ReviewCycle mCycle = TeamReviewService.getManagerCycle(); // CHANGED
                if (!TeamReviewService.isManagerEligible(c, mCycle)) {
                    res.message = 'Manager review is not available for you right now.';
                    return res;
                }
                if (mAction == 'MANAGER_LIST') {
                    TeamReviewService.fillManagerReviews(c, mCycle, res);
                    res.success = true;
                } else {
                    String mError = TeamReviewService.submitManagerReview(c, mCycle, req);
                    res.success = (mError == null);
                    res.message = mError != null ? mError : 'Done';
                    res.status  = mError == null ? 'MANAGER_REVIEWED' : null;
                }
                return res;
            }
            if (mAction == 'MY_RATINGS') {
                TeamReviewService.fillMyRatings(c, res);
                res.success = true;
                return res;
            }

            ReviewCycleResolver.ReviewCycle cycle = TeamReviewService.getOpenCycle(); // CHANGED
            if (!TeamReviewService.isReviewEligible(c, cycle)) {
                res.message = 'Quarterly review is not available for you right now.';
                return res;
            }

            String action = String.isBlank(req.action) ? 'FETCH' : req.action.toUpperCase();
            String error;

            if (action == 'FETCH') {
                TeamReviewService.fillReviewForm(c, cycle, res);
                res.success = true;
                return res;
            } else if (action == 'SAVE_DRAFT' || action == 'SUBMIT') {
                error = TeamReviewService.saveReview(c, cycle, req.answers, action == 'SUBMIT');
                res.status = action == 'SUBMIT' ? 'SUBMITTED' : 'DRAFT';
            } else if (action == 'CLEAR_DRAFT') {
                error = TeamReviewService.clearDraft(c, cycle);
                res.status = error == null ? 'NOT_STARTED' : 'SUBMITTED';
            } else {
                error = 'Unknown action: ' + action;
            }

            res.success = (error == null);
            res.message = error != null ? error : 'Done';

            // Return the record Id after save/submit
            if (error == null) {
                Quarterly_Review_Form__c savedRec = TeamReviewService.getReviewRecord(c.Id, cycle.DeveloperName);
                res.recordId = savedRec != null ? savedRec.Id : null;
            }
        } catch (Exception e) {
            res.success = false;
            res.message = 'Exception Thrown, Error: ' + e.getMessage() + '::Line ' + e.getLineNumber();
        }
        return res;
    }
}