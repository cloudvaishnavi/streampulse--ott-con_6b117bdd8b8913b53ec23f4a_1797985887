import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getFilterOptions from '@salesforce/apex/StreamPulseDashboardController.getFilterOptions';
import getDashboardData from '@salesforce/apex/StreamPulseDashboardController.getDashboardData';

const STATEMENT_COLUMNS = [
    {
        label: 'Statement #',
        fieldName: 'recordUrl',
        type: 'url',
        sortable: true,
        typeAttributes: { label: { fieldName: 'statementNumber' }, target: '_self' }
    },
    { label: 'Studio', fieldName: 'studioName', type: 'text', sortable: true },
    { label: 'Period', fieldName: 'periodLabel', type: 'text', sortable: true },
    { label: 'Total Views', fieldName: 'totalViews', type: 'number', sortable: true },
    {
        label: 'Total Revenue',
        fieldName: 'totalRevenue',
        type: 'currency',
        sortable: true,
        typeAttributes: { currencyCode: { fieldName: 'currencyCode' } }
    },
    {
        label: 'Royalty Amount',
        fieldName: 'totalRoyaltyAmount',
        type: 'currency',
        sortable: true,
        typeAttributes: { currencyCode: { fieldName: 'currencyCode' } }
    },
    { label: 'Currency', fieldName: 'currencyCode', type: 'text', sortable: true },
    { label: 'Statement Status', fieldName: 'statementStatus', type: 'text', sortable: true },
    { label: 'Payout Status', fieldName: 'payoutStatus', type: 'text', sortable: true }
];

const LINE_COLUMNS = [
    {
        label: 'Line #',
        fieldName: 'recordUrl',
        type: 'url',
        sortable: true,
        typeAttributes: { label: { fieldName: 'lineNumber' }, target: '_self' }
    },
    { label: 'Content Title', fieldName: 'contentTitle', type: 'text', sortable: true },
    { label: 'Territory', fieldName: 'territoryName', type: 'text', sortable: true },
    { label: 'Licence Ref', fieldName: 'licenceRef', type: 'text', sortable: true },
    { label: 'Views', fieldName: 'viewCount', type: 'number', sortable: true },
    { label: 'Revenue', fieldName: 'revenueAmount', type: 'currency', sortable: true },
    { label: 'Applied Tier', fieldName: 'appliedTier', type: 'text', sortable: true },
    { label: 'Effective Rate', fieldName: 'rateDisplay', type: 'text', sortable: true },
    { label: 'Royalty', fieldName: 'royaltyAmount', type: 'currency', sortable: true },
    { label: 'Status', fieldName: 'lineStatus', type: 'text', sortable: true }
];

const LICENCE_COLUMNS = [
    {
        label: 'Licence #',
        fieldName: 'recordUrl',
        type: 'url',
        typeAttributes: { label: { fieldName: 'licenceNumber' }, target: '_self' }
    },
    { label: 'Agreement Ref', fieldName: 'agreementRef', type: 'text' },
    { label: 'Studio', fieldName: 'studioName', type: 'text' },
    { label: 'Title', fieldName: 'contentTitle', type: 'text' },
    { label: 'End Date', fieldName: 'endDate', type: 'date' },
    { label: 'Days Left', fieldName: 'daysUntilExpiry', type: 'number' },
    { label: 'Status', fieldName: 'licenceStatus', type: 'text' },
    { label: 'Approval', fieldName: 'approvalStatus', type: 'text' }
];

const ALERT_COLUMNS = [
    { label: 'Alert ID', fieldName: 'alertName', type: 'text' },
    { label: 'Licence #', fieldName: 'licenceNumber', type: 'text' },
    { label: 'Alert Type', fieldName: 'alertType', type: 'text' },
    { label: 'Alert Date', fieldName: 'alertDate', type: 'date' },
    { label: 'Days Left', fieldName: 'daysToExpiry', type: 'number' },
    { label: 'Status', fieldName: 'status', type: 'text' },
    { label: 'Message', fieldName: 'message', type: 'text', wrapText: true }
];

const MONTH_OPTIONS = [
    { label: 'All Months', value: '' },
    { label: 'January', value: '1' },
    { label: 'February', value: '2' },
    { label: 'March', value: '3' },
    { label: 'April', value: '4' },
    { label: 'May', value: '5' },
    { label: 'June', value: '6' },
    { label: 'July', value: '7' },
    { label: 'August', value: '8' },
    { label: 'September', value: '9' },
    { label: 'October', value: '10' },
    { label: 'November', value: '11' },
    { label: 'December', value: '12' }
];

const LICENCE_STATUS_OPTIONS = [
    { label: 'All Statuses', value: '' },
    { label: 'Draft', value: 'Draft' },
    { label: 'Pending Approval', value: 'Pending Approval' },
    { label: 'Approved', value: 'Approved' },
    { label: 'Active', value: 'Active' },
    { label: 'Expiring Soon', value: 'Expiring Soon' },
    { label: 'Expired', value: 'Expired' },
    { label: 'Suspended', value: 'Suspended' },
    { label: 'Terminated', value: 'Terminated' }
];

const STATEMENT_STATUS_OPTIONS = [
    { label: 'All Statuses', value: '' },
    { label: 'Draft', value: 'Draft' },
    { label: 'Calculated', value: 'Calculated' },
    { label: 'Pending Review', value: 'Pending Review' },
    { label: 'Approved', value: 'Approved' },
    { label: 'Paid', value: 'Paid' },
    { label: 'Disputed', value: 'Disputed' },
    { label: 'Missing Config', value: 'Missing Config' }
];

export default class StreamPulseRoyaltyDashboard extends LightningElement {
    statementColumns = STATEMENT_COLUMNS;
    lineColumns = LINE_COLUMNS;
    licenceColumns = LICENCE_COLUMNS;
    alertColumns = ALERT_COLUMNS;
    monthOptions = MONTH_OPTIONS;
    licenceStatusOptions = LICENCE_STATUS_OPTIONS;
    statementStatusOptions = STATEMENT_STATUS_OPTIONS;

    studioOptions = [{ label: 'All Studios', value: '' }];
    contentOptions = [{ label: 'All Titles', value: '' }];
    territoryOptions = [{ label: 'All Territories', value: '' }];
    yearOptions = [{ label: 'All Years', value: '' }];

    filters = {
        studioId: '',
        contentId: '',
        territoryId: '',
        periodYear: '',
        periodMonth: '',
        licenceStatus: '',
        statementStatus: '',
        searchTerm: ''
    };

    kpis = {
        totalStudios: 0,
        totalContents: 0,
        activeLicences: 0,
        expiringSoonLicences: 0,
        totalViews: 0,
        totalRevenue: 0,
        verifiedTotalRoyalties: 0,
        pendingStatements: 0,
        missingConfigStatements: 0
    };
    totals = { totalViews: 0, totalRevenue: 0, totalRoyalties: 0, statementCount: 0 };
    statements = [];
    lines = [];
    licenceMonitoring = {
        activeCount: 0,
        pendingApprovalCount: 0,
        expiringSoonCount: 0,
        expiredCount: 0,
        expiringLicences: [],
        pendingLicences: [],
        recentAlerts: []
    };

    royaltyConfigAvailable = true;
    configMessage = '';
    errorMessage = '';
    isLoading = true;

    stmtSortBy = 'periodLabel';
    stmtSortDir = 'desc';
    lineSortBy = 'viewCount';
    lineSortDir = 'desc';

    wiredFilterResult;
    wiredDataResult;

    @wire(getFilterOptions)
    wiredFilters(result) {
        this.wiredFilterResult = result;
        if (result.data) {
            this.studioOptions = [{ label: 'All Studios', value: '' }, ...(result.data.studios || [])];
            this.contentOptions = [{ label: 'All Titles', value: '' }, ...(result.data.contents || [])];
            this.territoryOptions = [{ label: 'All Territories', value: '' }, ...(result.data.territories || [])];
            this.yearOptions = [{ label: 'All Years', value: '' }, ...(result.data.years || [])];
            this.royaltyConfigAvailable = result.data.royaltyConfigAvailable;
            this.configMessage = result.data.royaltyConfigMessage || '';
        } else if (result.error) {
            this.errorMessage = this.extractError(result.error);
        }
    }

    @wire(getDashboardData, {
        studioId: '$studioIdParam',
        contentId: '$contentIdParam',
        territoryId: '$territoryIdParam',
        periodYear: '$periodYearParam',
        periodMonth: '$periodMonthParam',
        licenceStatus: '$licenceStatusParam',
        statementStatus: '$statementStatusParam',
        searchTerm: '$searchTermParam'
    })
    wiredDashboard(result) {
        this.wiredDataResult = result;
        if (result.data) {
            this.kpis = result.data.kpis || this.kpis;
            this.totals = result.data.totals || this.totals;
            this.statements = result.data.statements || [];
            this.lines = result.data.lines || [];
            this.licenceMonitoring = result.data.licenceMonitoring || this.licenceMonitoring;
            this.royaltyConfigAvailable = result.data.royaltyConfigAvailable;
            this.configMessage = result.data.royaltyConfigMessage || '';
            this.errorMessage = '';
            this.isLoading = false;
        } else if (result.error) {
            this.errorMessage = this.extractError(result.error);
            this.isLoading = false;
        }
    }

    get studioIdParam() {
        return this.filters.studioId || null;
    }
    get contentIdParam() {
        return this.filters.contentId || null;
    }
    get territoryIdParam() {
        return this.filters.territoryId || null;
    }
    get periodYearParam() {
        return this.filters.periodYear ? parseInt(this.filters.periodYear, 10) : null;
    }
    get periodMonthParam() {
        return this.filters.periodMonth ? parseInt(this.filters.periodMonth, 10) : null;
    }
    get licenceStatusParam() {
        return this.filters.licenceStatus || null;
    }
    get statementStatusParam() {
        return this.filters.statementStatus || null;
    }
    get searchTermParam() {
        return this.filters.searchTerm || null;
    }

    get showConfigBanner() {
        return !this.royaltyConfigAvailable;
    }
    get configBadgeLabel() {
        return this.royaltyConfigAvailable ? 'Rate Metadata Active' : 'Pending Task 1.3 Config';
    }
    get configBadgeClass() {
        return this.royaltyConfigAvailable ? 'sp-badge sp-badge-ok' : 'sp-badge sp-badge-warn';
    }
    get hasVerifiedRoyalties() {
        return this.kpis.verifiedTotalRoyalties > 0 || (this.royaltyConfigAvailable && this.kpis.missingConfigStatements === 0);
    }
    get verifiedRoyaltyMeta() {
        return this.kpis.missingConfigStatements > 0
            ? `${this.kpis.missingConfigStatements} statement(s) pending rate config`
            : 'Calculated / Approved / Paid';
    }

    get hasStatements() {
        return this.statements && this.statements.length > 0;
    }
    get hasLines() {
        return this.lines && this.lines.length > 0;
    }
    get hasExpiringLicences() {
        return this.licenceMonitoring.expiringLicences && this.licenceMonitoring.expiringLicences.length > 0;
    }
    get hasPendingLicences() {
        return this.licenceMonitoring.pendingLicences && this.licenceMonitoring.pendingLicences.length > 0;
    }
    get hasAlerts() {
        return this.licenceMonitoring.recentAlerts && this.licenceMonitoring.recentAlerts.length > 0;
    }
    get statementsTabLabel() {
        return `Royalty Statements (${this.statements.length})`;
    }
    get linesTabLabel() {
        return `Royalty Lines (${this.lines.length})`;
    }

    get sortedStatements() {
        return this.sortData(this.statements, this.stmtSortBy, this.stmtSortDir);
    }
    get sortedLines() {
        return this.sortData(this.lines, this.lineSortBy, this.lineSortDir);
    }

    handleFilterChange(event) {
        const field = event.target.name;
        const val = event.detail ? event.detail.value : event.target.value;
        this.isLoading = true;
        this.filters = { ...this.filters, [field]: val || '' };
    }

    handleResetFilters() {
        this.isLoading = true;
        this.filters = {
            studioId: '',
            contentId: '',
            territoryId: '',
            periodYear: '',
            periodMonth: '',
            licenceStatus: '',
            statementStatus: '',
            searchTerm: ''
        };
    }

    handleStmtSort(event) {
        this.stmtSortBy = event.detail.fieldName === 'recordUrl' ? 'statementNumber' : event.detail.fieldName;
        this.stmtSortDir = event.detail.sortDirection;
    }

    handleLineSort(event) {
        this.lineSortBy = event.detail.fieldName === 'recordUrl' ? 'lineNumber' : event.detail.fieldName;
        this.lineSortDir = event.detail.sortDirection;
    }

    async handleRefresh() {
        this.isLoading = true;
        try {
            await Promise.all([
                this.wiredFilterResult ? refreshApex(this.wiredFilterResult) : Promise.resolve(),
                this.wiredDataResult ? refreshApex(this.wiredDataResult) : Promise.resolve()
            ]);
        } catch (err) {
            this.errorMessage = this.extractError(err);
        } finally {
            this.isLoading = false;
        }
    }

    sortData(rows, fieldName, direction) {
        if (!rows || rows.length === 0) {
            return [];
        }
        const clone = [...rows];
        const factor = direction === 'asc' ? 1 : -1;
        clone.sort((a, b) => {
            const va = a[fieldName] === undefined || a[fieldName] === null ? '' : a[fieldName];
            const vb = b[fieldName] === undefined || b[fieldName] === null ? '' : b[fieldName];
            if (typeof va === 'number' && typeof vb === 'number') {
                return (va - vb) * factor;
            }
            return String(va).localeCompare(String(vb)) * factor;
        });
        return clone;
    }

    extractError(error) {
        if (error?.body?.message) {
            return error.body.message;
        }
        if (typeof error?.message === 'string') {
            return error.message;
        }
        return 'An unexpected error occurred.';
    }
}
