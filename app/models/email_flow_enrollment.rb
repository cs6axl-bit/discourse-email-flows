# frozen_string_literal: true

class EmailFlowEnrollment < ActiveRecord::Base
  self.table_name = "email_flow_enrollments"

  belongs_to :flow, class_name: "EmailFlow", foreign_key: "email_flow_id"

  STATUSES = %w[active completed paused unsubscribed].freeze

  validates :email_flow_id, presence: true
  validates :user_id, presence: true,
            uniqueness: { scope: :email_flow_id, message: "already enrolled in this flow" }
  validates :status, inclusion: { in: STATUSES }

  scope :active, -> { where(status: "active") }

  def as_json(options = {})
    user = User.find_by(id: user_id)
    super(options).merge(
      "username" => user&.username,
      "email"    => user&.email,
    )
  end
end
