import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';


export default class OpenLwcTabAction extends NavigationMixin(LightningElement) {

    @api recordId;


    @api invoke() {
        this[NavigationMixin.Navigate]({
            type: "standard__navItemPage",
            attributes: {
                apiName: "Salary_Slip_Generator"
            },
            state: {
                c__recordId: this.recordId
            }
        });
    }
}