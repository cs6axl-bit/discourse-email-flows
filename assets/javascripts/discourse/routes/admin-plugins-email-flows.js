import DiscourseRoute from "discourse/routes/discourse";
import { ajax } from "discourse/lib/ajax";

export default class AdminPluginsEmailFlowsRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/email-flows");
  }

  setupController(controller, model) {
    super.setupController(controller, model);
    controller.set("flows", model.flows || []);
  }
}
