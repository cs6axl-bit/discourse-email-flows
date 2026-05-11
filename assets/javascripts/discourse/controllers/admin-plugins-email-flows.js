import Controller from "@ember/controller";
import { action } from "@ember/object";
import { tracked } from "@glimmer/tracking";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";

export default class AdminPluginsEmailFlowsController extends Controller {
  // ── Flows list ──────────────────────────────────────────
  @tracked flows = [];
  @tracked selectedFlow = null;
  @tracked enrollments = [];
  @tracked enrollmentPage = 0;
  @tracked enrollmentTotal = 0;
  @tracked showEnrollments = false;

  // ── Create flow form ────────────────────────────────────
  @tracked showCreateForm = false;
  @tracked newFlowKey = "";
  @tracked newFlowName = "";
  @tracked newFlowDescription = "";
  @tracked newFlowCategoryId = "";
  @tracked newFlowNotificationLevel = "3";
  @tracked newFlowMaxEmails = "";
  @tracked newFlowExcludedDomains = "";
  @tracked newFlowCustomSql = "";

  // ── Step form ───────────────────────────────────────────
  @tracked showStepForm = false;
  @tracked editingStep = null;
  @tracked stepFlowId = null;
  @tracked stepNumber = "";
  @tracked stepDelayHours = "0";
  @tracked stepSubject = "";
  @tracked stepPreheader = "";
  @tracked stepBodyHtml = "";
  @tracked stepEnabled = true;

  // ── Eligible count ──────────────────────────────────────
  @tracked eligibleCount = null;

  get notificationLevels() {
    return [
      { id: "3", label: "Watching (3)" },
      { id: "4", label: "Watching First Post (4)" },
      { id: "2", label: "Tracking (2)" },
    ];
  }

  // ── Flow CRUD ────────────────────────────────────────────

  @action
  toggleCreateForm() {
    this.showCreateForm = !this.showCreateForm;
  }

  @action
  async createFlow() {
    if (!this.newFlowKey || !this.newFlowName || !this.newFlowCategoryId) {
      alert("Flow Key, Name, and Category ID are required.");
      return;
    }

    const conditions = {};
    if (this.newFlowMaxEmails)
      conditions.max_total_flow_emails = parseInt(this.newFlowMaxEmails, 10);
    if (this.newFlowExcludedDomains)
      conditions.excluded_domains = this.newFlowExcludedDomains
        .split(",")
        .map((d) => d.trim())
        .filter(Boolean);
    if (this.newFlowCustomSql) conditions.custom_sql = this.newFlowCustomSql;

    try {
      const result = await ajax("/admin/plugins/email-flows", {
        type: "POST",
        data: {
          flow: {
            flow_key: this.newFlowKey,
            name: this.newFlowName,
            description: this.newFlowDescription,
            trigger_category_id: parseInt(this.newFlowCategoryId, 10),
            trigger_notification_level: parseInt(
              this.newFlowNotificationLevel,
              10
            ),
            enrollment_conditions: conditions,
          },
        },
      });
      this.flows = [result.flow, ...this.flows];
      this._resetCreateForm();
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async enableFlow(flow) {
    try {
      const result = await ajax(`/admin/plugins/email-flows/${flow.id}/enable`, {
        type: "PUT",
      });
      this._replaceFlow(result.flow);
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async disableFlow(flow) {
    try {
      const result = await ajax(
        `/admin/plugins/email-flows/${flow.id}/disable`,
        { type: "PUT" }
      );
      this._replaceFlow(result.flow);
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async deleteFlow(flow) {
    if (!confirm(`Delete flow "${flow.flow_key}"? This cannot be undone.`))
      return;
    try {
      await ajax(`/admin/plugins/email-flows/${flow.id}`, { type: "DELETE" });
      this.flows = this.flows.filter((f) => f.id !== flow.id);
      if (this.selectedFlow?.id === flow.id) this.selectedFlow = null;
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async countEligible(flow) {
    try {
      const result = await ajax(
        `/admin/plugins/email-flows/${flow.id}/count_eligible`
      );
      this.eligibleCount = result.count;
      alert(`Eligible users for "${flow.flow_key}": ${result.count}`);
    } catch (e) {
      popupAjaxError(e);
    }
  }

  // ── Flow selection / step panel ──────────────────────────

  @action
  selectFlow(flow) {
    if (this.selectedFlow?.id === flow.id) {
      this.selectedFlow = null;
    } else {
      this.selectedFlow = flow;
      this.showStepForm = false;
      this.editingStep = null;
      this.showEnrollments = false;
    }
  }

  // ── Enrollments ──────────────────────────────────────────

  @action
  async loadEnrollments(flow, page = 0) {
    try {
      const result = await ajax(
        `/admin/plugins/email-flows/${flow.id}/enrollments?page=${page}`
      );
      this.enrollments = result.enrollments;
      this.enrollmentPage = result.page;
      this.enrollmentTotal = result.total;
      this.selectedFlow = flow;
      this.showEnrollments = true;
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  nextEnrollmentPage() {
    if ((this.enrollmentPage + 1) * 50 < this.enrollmentTotal) {
      this.loadEnrollments(this.selectedFlow, this.enrollmentPage + 1);
    }
  }

  @action
  prevEnrollmentPage() {
    if (this.enrollmentPage > 0) {
      this.loadEnrollments(this.selectedFlow, this.enrollmentPage - 1);
    }
  }

  // ── Step CRUD ─────────────────────────────────────────────

  @action
  openNewStepForm(flow) {
    this.selectedFlow = flow;
    this.editingStep = null;
    this._resetStepForm();
    const maxStep = Math.max(0, ...(flow.steps || []).map((s) => s.step_number));
    this.stepNumber = String(maxStep + 1);
    this.showStepForm = true;
  }

  @action
  openEditStepForm(step) {
    this.editingStep = step;
    this.stepNumber = String(step.step_number);
    this.stepDelayHours = String(step.delay_hours);
    this.stepSubject = step.subject_line;
    this.stepPreheader = step.preheader_line || "";
    this.stepBodyHtml = step.email_body_html;
    this.stepEnabled = step.enabled;
    this.showStepForm = true;
  }

  @action
  cancelStepForm() {
    this.showStepForm = false;
    this.editingStep = null;
  }

  @action
  async saveStep() {
    if (!this.selectedFlow) return;

    const data = {
      step: {
        step_number: parseInt(this.stepNumber, 10),
        delay_hours: parseInt(this.stepDelayHours, 10),
        subject_line: this.stepSubject,
        preheader_line: this.stepPreheader,
        email_body_html: this.stepBodyHtml,
        enabled: this.stepEnabled,
      },
    };

    try {
      let result;
      if (this.editingStep) {
        result = await ajax(
          `/admin/plugins/email-flows/${this.selectedFlow.id}/steps/${this.editingStep.id}`,
          { type: "PUT", data }
        );
        this._updateStepInFlow(this.selectedFlow, result.step);
      } else {
        result = await ajax(
          `/admin/plugins/email-flows/${this.selectedFlow.id}/steps`,
          { type: "POST", data }
        );
        this._addStepToFlow(this.selectedFlow, result.step);
      }
      this.showStepForm = false;
      this.editingStep = null;
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async deleteStep(flow, step) {
    if (!confirm(`Delete step ${step.step_number}?`)) return;
    try {
      await ajax(`/admin/plugins/email-flows/${flow.id}/steps/${step.id}`, {
        type: "DELETE",
      });
      this._removeStepFromFlow(flow, step);
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async testSendStep(flow, step) {
    try {
      const result = await ajax(
        `/admin/plugins/email-flows/${flow.id}/test_send`,
        { type: "POST", data: { step_id: step.id } }
      );
      alert(`Test email sent to ${result.to}`);
    } catch (e) {
      popupAjaxError(e);
    }
  }

  // ── Helpers ──────────────────────────────────────────────

  _resetCreateForm() {
    this.newFlowKey = "";
    this.newFlowName = "";
    this.newFlowDescription = "";
    this.newFlowCategoryId = "";
    this.newFlowNotificationLevel = "3";
    this.newFlowMaxEmails = "";
    this.newFlowExcludedDomains = "";
    this.newFlowCustomSql = "";
    this.showCreateForm = false;
  }

  _resetStepForm() {
    this.stepNumber = "";
    this.stepDelayHours = "0";
    this.stepSubject = "";
    this.stepPreheader = "";
    this.stepBodyHtml = "";
    this.stepEnabled = true;
  }

  _replaceFlow(updated) {
    this.flows = this.flows.map((f) => (f.id === updated.id ? updated : f));
    if (this.selectedFlow?.id === updated.id) this.selectedFlow = updated;
  }

  _addStepToFlow(flow, step) {
    const updated = {
      ...flow,
      steps: [...(flow.steps || []), step].sort(
        (a, b) => a.step_number - b.step_number
      ),
    };
    this._replaceFlow(updated);
  }

  _updateStepInFlow(flow, updated) {
    const steps = (flow.steps || []).map((s) =>
      s.id === updated.id ? updated : s
    );
    this._replaceFlow({ ...flow, steps });
  }

  _removeStepFromFlow(flow, step) {
    const steps = (flow.steps || []).filter((s) => s.id !== step.id);
    this._replaceFlow({ ...flow, steps });
  }
}
