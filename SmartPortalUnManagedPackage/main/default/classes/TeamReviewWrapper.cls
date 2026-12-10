global class TeamReviewWrapper {

    global class TeamRequest {
        public String  action;          // LIST | DETAIL | SUBMIT_RATING
        public String  email;
        public String  contactId;
        public String  cycleName;       // LIST (optional)
        public String  recordId;        // DETAIL, SUBMIT_RATING
        public Integer managerRating;   // SUBMIT_RATING
        public String  strengths;
        public String  areasToImprove;
        public String  comments;
    }

    global class SimpleResponse {
        public Boolean success = false;
        public String  message;
    }

    global class CycleInfo {
        public String  name;
        public String  label;
        public Date    periodStart;
        public Date    periodEnd;
        public Date    ratingLastDate;
        public Boolean ratingOpen;
    }
    global class CycleOption {
        public String name;
        public String label;
        public Date   periodStart;
        public Date   periodEnd;
    }
    global class Summary {
        public Integer people = 0;
        public Integer waitingForRating = 0;
        public Integer rated = 0;
        public Integer formNotSubmitted = 0;
    }
    global class ReviewRow {
        public String  recordId;
        public String  employeeId;
        public String  employeeName;
        public String  role;
        public String  formStatus;      // NOT_STARTED | DRAFT | SUBMITTED | MANAGER_REVIEWED
        public Date    submittedDate;
        public Decimal managerRating;
        public Decimal aiRating;
        public Decimal finalRating;
        public String  action;          // REVIEW | VIEW | NONE
    }
    global class ListResponse {
        public Boolean success = false;
        public String  message;
        public CycleInfo cycle;
        public List<CycleOption> cycles = new List<CycleOption>();
        public Summary summary = new Summary();
        public List<ReviewRow> reviews = new List<ReviewRow>();
    }

    global class DetailAnswer {
        public String  questionId;
        public String  sectionTitle;
        public String  questionType;
        public String  questionText;
        public Integer rating;
        public String  reason;
        public String  text;
    }
    global class ManagerPart {
        public Decimal managerRating;
        public String  strengths;
        public String  areasToImprove;
        public String  comments;
    }
    global class DetailResponse {
        public Boolean success = false;
        public String  message;
        public String  recordId;
        public String  employeeName;
        public String  role;
        public String  formStatus;
        public Date    submittedDate;
        public String  cycleLabel;
        public Date    ratingLastDate;
        public Boolean canSubmit = false;
        public List<DetailAnswer> answers = new List<DetailAnswer>();
        public ManagerPart managerReview = new ManagerPart();
        public Decimal aiRating;
        public Decimal finalRating;
    }

    global class RatingResponse {
        public Boolean success = false;
        public String  message;
        public String  formStatus;
        public Decimal managerRating;
        public Decimal finalRating;
    }
}