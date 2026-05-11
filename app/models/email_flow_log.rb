# frozen_string_literal: true

class EmailFlowLog < ActiveRecord::Base
  self.table_name = "email_flow_logs"

  validates :status, presence: true

  scope :sent,   -> { where(status: "sent") }
  scope :failed, -> { where(status: "failed") }
end
