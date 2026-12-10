import { LightningElement, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getEmployees from '@salesforce/apex/EmployeeLwcController.getEmployees';
import runBatch from '@salesforce/apex/EmployeeLwcController.runBatch';
import getBatchSummary from '@salesforce/apex/EmployeeLwcController.getBatchSummary';
import getJobStatus from '@salesforce/apex/EmployeeLwcController.getJobStatus';


export default class SalaryScreenFlowLwc extends NavigationMixin(LightningElement) {

    batchJobId;
    batchSummary;
    jobPollingId;
    summaryPollingId;
    pollCount = 0;

    recordId;
    accountRecordId;
    jobStatus;

    showTable = true;
    showDates = false;
    showResults = false;
    allSelected = true;
    data = [];
    selectedRows = [];
    today = new Date().toISOString().split('T')[0];
    salaryCreditDate = new Date().toISOString().split('T')[0];
    salarySlipGenerateDate = new Date().toISOString().split('T')[0];

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            this.recordId = currentPageReference.state.c__recordId;
        }
    }


    @wire(getEmployees, { accountId: '$recordId' })
    wiredAccounts({ data, error }) {
        if (data) {

            this.data = data.map(emp => ({
                ...emp,
                selected: true,
                emailLink: emp.Email ? `mailto:${emp.Email}` : ''

            }));

            this.accountRecordId = this.recordId;

            this.selectedRows = this.data.map(emp => emp.Id);
            this.allSelected = true;

        } else if (error) {
            console.error(error);
        }
    }

    handleEmployeeClick(event) {
        event.preventDefault();

        const recordId = event.currentTarget.dataset.id;

        this[NavigationMixin.GenerateUrl]({
            type: 'standard__recordPage',
            attributes: {
                recordId: recordId,
                objectApiName: 'Contact',
                actionName: 'view'
            }
        }).then(url => {
            window.open(url, '_blank');
        });
    }

    handleRowSelection(event) {
        const id = event.target.value;
        const checked = event.target.checked;

        this.data = this.data.map(emp =>
            emp.Id === id
                ? { ...emp, selected: checked }
                : emp
        );

        this.selectedRows = this.data
            .filter(emp => emp.selected)
            .map(emp => emp.Id);

        this.allSelected = this.selectedRows.length === this.data.length;
    }

    handleSelectAll(event) {
        const checked = event.target.checked;

        this.allSelected = checked;

        this.data = this.data.map(emp => ({
            ...emp,
            selected: checked
        }));

        this.selectedRows = checked
            ? this.data.map(emp => emp.Id)
            : [];
    }

    handleDateChange(event) {
        const input = event.target;
        const selectedDate = input.value;

        if (selectedDate > this.today) {
            input.setCustomValidity('Cannot select future date.');
            input.reportValidity();
            return;
        }

        input.setCustomValidity('');
        input.reportValidity();

        if (input.name === 'salaryCreditDate') {
            this.salaryCreditDate = selectedDate;
        } else if (input.name === 'salarySlipGenerateDate') {
            if (this.salaryCreditDate === this.salarySlipGenerateDate) {
                this.salaryCreditDate = selectedDate;
            }
            this.salarySlipGenerateDate = selectedDate;
        }
    }

    async handleRunBatch() {

        const inputs = this.template.querySelectorAll('lightning-input');
        let isValid = true;

        inputs.forEach(input => {
            input.reportValidity();
            if (!input.checkValidity()) {
                isValid = false;
            }
        });

        if (!isValid) {
            return;
        }

        if (!this.selectedRows || this.selectedRows.length === 0) {
            this.showToast('Error', 'Please select at least one employee.', 'error');
            return;
        }

        try {
            console.log('recordId:', this.recordId);
            console.log('accountRecordId:', this.accountRecordId);
            console.log('selectedRows:', this.selectedRows);
            this.batchJobId = await runBatch({
                employeeIds: this.selectedRows,
                salaryCreditDate: this.salaryCreditDate,
                salarySlipGenerateDate: this.salarySlipGenerateDate,
                accountId: this.recordId
            });

            this.showToast(
                'Success',
                'Salary slip batch started successfully.',
                'success'
            );
            this.batchSummary = null;
            this.showDates = false;
            this.showResults = true;


            this.startPolling();

        } catch (error) {
            this.showToast('Error', error.body.message, 'error');
        }
    }


    startPolling() {

        this.pollCount = 0;

        this.jobPollingId = setInterval(async () => {

            this.pollCount++;

            if (this.pollCount >= 150) {

                clearInterval(this.jobPollingId);
                clearInterval(this.summaryPollingId);

                this.jobPollingId = null;
                this.summaryPollingId = null;

                this.showToast(
                    'Error',
                    'Timed out waiting for batch results.',
                    'error'
                );

                return;
            }

            try {

                const job = await getJobStatus({
                    jobId: this.batchJobId
                });

                this.jobStatus = job;

                if (
                    job.Status === 'Completed' ||
                    job.Status === 'Failed' ||
                    job.Status === 'Aborted'
                ) {
                    clearInterval(this.jobPollingId);
                    this.jobPollingId = null;
                }

            } catch (error) {
                console.error(error);
            }

        }, 100);


        this.summaryPollingId = setInterval(async () => {

            try {

                const summary = await getBatchSummary({
                    jobId: this.batchJobId
                });

                if (summary) {

                    this.batchSummary = summary;

                    clearInterval(this.summaryPollingId);
                    this.summaryPollingId = null;
                }

            } catch (error) {
                console.error(error);
            }

        }, 3000);

    }

    handleNextPrevious() {
        if (this.showTable == true) {

            this.showTable = false;
            this.showDates = true;

        } else {

            this.showTable = true;
            this.showDates = false;

        }
    }

    handleCloseTab() {
        // Reset screens
        this.showTable = true;
        this.showDates = false;
        this.showResults = false;

        // Reset batch info
        this.batchJobId = null;
        this.batchSummary = null;
        this.batchJobId = null;
        this.batchSummary = null;
        this.jobStatus = null;
        this.pollCount = 0;

        // Stop polling
        if (this.jobPollingId) {
            clearInterval(this.jobPollingId);
            this.jobPollingId = null;
        }

        if (this.summaryPollingId) {
            clearInterval(this.summaryPollingId);
            this.summaryPollingId = null;
        }

        // Reset dates to today
        this.today = new Date().toISOString().split('T')[0];
        this.salaryCreditDate = this.today;
        this.salarySlipGenerateDate = this.today;

        // Select all employees again
        this.data = this.data.map(emp => ({
            ...emp,
            selected: true
        }));

        this.selectedRows = this.data.map(emp => emp.Id);
        this.allSelected = true;

        if (this.recordId) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: this.recordId,
                    actionName: 'view'
                }
            });

        } else {

            this[NavigationMixin.Navigate]({
                type: 'standard__objectPage',
                attributes: {
                    objectApiName: 'Contact',
                    actionName: 'home'
                }
            });
        }

    }

    disconnectedCallback() {

        console.log('disconnected');


        if (this.pollingId) {
            clearInterval(this.pollingId);
        }

    }

    get employeeCount() {
        return this.selectedRows.length;
    }

    get totalEmployees() {
        return this.data.length;
    }

    get salaryMonth() {
        if (!this.salarySlipGenerateDate) {
            return '';
        }

        const date = new Date(this.salarySlipGenerateDate);

        date.setMonth(date.getMonth() - 1);

        return date.toLocaleDateString('en-US', {
            month: 'long',
            year: 'numeric'
        });
    }


    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }

    get progressPercent() {

        if (
            !this.jobStatus ||
            !this.jobStatus.TotalJobItems
        ) {
            return 0;
        }

        return Math.round(
            (this.jobStatus.JobItemsProcessed /
                this.jobStatus.TotalJobItems) * 100
        );
    }

    get progressLabel() {

        if (!this.jobStatus) {
            return '';
        }

        return `${this.jobStatus.JobItemsProcessed} of ${this.jobStatus.TotalJobItems} batches processed`;
    }


    get progressStyle() {
        return `width:${this.progressPercent}%;`;
    }

    get isCompleted() {
        return this.progressPercent >= 100;
    }

}