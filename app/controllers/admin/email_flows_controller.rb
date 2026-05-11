# frozen_string_literal: true

class Admin::EmailFlowsController < Admin::AdminController
  # ──────────────────────────────────────────────────────────
  # Flows
  # ──────────────────────────────────────────────────────────

  def index
    flows = EmailFlow.all.order(:id).includes(:steps)
    render json: { flows: flows.map(&:as_json) }
  end

  def create
    flow = EmailFlow.new(flow_params)
    if flow.save
      render json: { flow: flow.as_json }, status: :created
    else
      render json: { errors: flow.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def enable
    flow = find_flow
    flow.update!(enabled: true)
    render json: { flow: flow.as_json }
  end

  def disable
    flow = find_flow
    flow.update!(enabled: false)
    render json: { flow: flow.as_json }
  end

  def destroy
    flow = find_flow
    flow.destroy!
    render json: { success: true }
  end

  # ──────────────────────────────────────────────────────────
  # Enrollment condition helpers
  # ──────────────────────────────────────────────────────────

  def count_eligible
    flow = find_flow

    conditions = flow.enrollment_conditions
    sql        = build_eligible_sql(conditions, flow)

    begin
      count = DB.query_single(sql).first.to_i
      render json: { count: count }
    rescue => e
      render json: { errors: ["SQL error: #{e.message}"] }, status: :unprocessable_entity
    end
  end

  # ──────────────────────────────────────────────────────────
  # Test send
  # ──────────────────────────────────────────────────────────

  def test_send
    flow     = find_flow
    step_id  = params[:step_id].to_i
    step     = flow.steps.find_by(id: step_id)
    return render json: { errors: ["Step not found"] }, status: :not_found unless step

    begin
      message = EmailFlowMailer.flow_email(current_user, step, flow)
      message.deliver_now
      render json: { success: true, to: current_user.email }
    rescue => e
      render json: { errors: [e.message] }, status: :unprocessable_entity
    end
  end

  # ──────────────────────────────────────────────────────────
  # Enrollments
  # ──────────────────────────────────────────────────────────

  def enrollments
    flow   = find_flow
    page   = (params[:page] || 0).to_i
    limit  = 50

    records = flow.enrollments
                  .order("enrolled_at DESC")
                  .limit(limit)
                  .offset(page * limit)

    render json: {
      enrollments: records.map(&:as_json),
      total:       flow.enrollments.count,
      page:        page,
    }
  end

  # ──────────────────────────────────────────────────────────
  # Steps
  # ──────────────────────────────────────────────────────────

  def create_step
    flow = find_flow
    step = flow.steps.new(step_params)
    if step.save
      render json: { step: step.as_json }, status: :created
    else
      render json: { errors: step.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def update_step
    flow = find_flow
    step = flow.steps.find_by(id: params[:step_id])
    return render json: { errors: ["Step not found"] }, status: :not_found unless step

    if step.update(step_params)
      render json: { step: step.as_json }
    else
      render json: { errors: step.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy_step
    flow = find_flow
    step = flow.steps.find_by(id: params[:step_id])
    return render json: { errors: ["Step not found"] }, status: :not_found unless step

    step.destroy!
    render json: { success: true }
  end

  private

  def find_flow
    EmailFlow.find(params[:id])
  end

  def flow_params
    p = params.require(:flow).permit(
      :flow_key,
      :name,
      :description,
      :trigger_category_id,
      :trigger_notification_level,
      enrollment_conditions: %i[],
    )

    # enrollment_conditions comes in as a hash — permit it manually
    if params[:flow][:enrollment_conditions].is_a?(ActionController::Parameters)
      p[:enrollment_conditions] = params[:flow][:enrollment_conditions].permit(
        :max_total_flow_emails,
        :excluded_domains,
        :custom_sql,
      ).to_h
    end

    p
  end

  def step_params
    params.require(:step).permit(
      :step_number,
      :delay_hours,
      :subject_line,
      :preheader_line,
      :email_body_html,
      :enabled,
    )
  end

  def build_eligible_sql(conditions, flow)
    clauses = []

    if conditions["excluded_domains"].present?
      domains = Array(conditions["excluded_domains"])
               .map { |d| "'#{d.to_s.downcase.gsub("'", "''")}'" }
               .join(", ")
      clauses << "split_part(u.email, '@', 2) NOT IN (#{domains})"
    end

    if conditions["max_total_flow_emails"].present?
      max = conditions["max_total_flow_emails"].to_i
      clauses << "(SELECT COUNT(*) FROM email_flow_logs l WHERE l.user_id = u.id AND l.status = 'sent') < #{max}"
    end

    # Only count users who watch this category and are not already enrolled
    watching_level = flow.trigger_notification_level
    category_id    = flow.trigger_category_id

    base = <<~SQL
      SELECT COUNT(*) FROM users u
      WHERE u.active = true
        AND u.suspended_at IS NULL
        AND EXISTS (
          SELECT 1 FROM category_users cu
          WHERE cu.user_id = u.id
            AND cu.category_id = #{category_id}
            AND cu.notification_level = #{watching_level}
        )
        AND NOT EXISTS (
          SELECT 1 FROM email_flow_enrollments en
          WHERE en.user_id = u.id AND en.email_flow_id = #{flow.id}
        )
    SQL

    if conditions["custom_sql"].present?
      clauses << conditions["custom_sql"].gsub(/\A\s*AND\s+/i, "")
    end

    clauses.each { |c| base += "\n  AND #{c}" }
    base
  end
end
