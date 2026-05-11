# frozen_string_literal: true

class EmailFlow < ActiveRecord::Base
  self.table_name = "email_flows"

  has_many :steps,
           -> { order(step_number: :asc) },
           class_name: "EmailFlowStep",
           foreign_key: "email_flow_id",
           dependent: :destroy

  has_many :enrollments,
           class_name: "EmailFlowEnrollment",
           foreign_key: "email_flow_id",
           dependent: :destroy

  NOTIFICATION_LEVELS = {
    watching:          3,
    tracking:          2,
    watching_first_post: 4,
  }.freeze

  validates :flow_key,
            presence: true,
            uniqueness: true,
            format: {
              with: /\A[a-z0-9_]+\z/,
              message: "only lowercase letters, numbers, and underscores"
            }
  validates :name, presence: true
  validates :trigger_category_id, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :trigger_notification_level,
            inclusion: { in: NOTIFICATION_LEVELS.values }

  scope :enabled, -> { where(enabled: true) }

  def enrollment_conditions
    super || {}
  end

  def queue_stats
    DB.query(
      "SELECT status, COUNT(*) AS cnt FROM email_flow_queue WHERE email_flow_id = ? GROUP BY status",
      id
    ).each_with_object({}) { |r, h| h[r.status] = r.cnt }
  end

  def as_json(options = {})
    super(options).merge(
      "steps"      => steps.map(&:as_json),
      "queue_stats" => queue_stats,
      "enrolled_count" => enrollments.count,
    )
  end
end
