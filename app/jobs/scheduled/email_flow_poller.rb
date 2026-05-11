# frozen_string_literal: true

module Jobs
  class EmailFlowPoller < ::Jobs::Scheduled
    every SiteSetting.respond_to?(:email_flows_poller_every_minutes) ?
          SiteSetting.email_flows_poller_every_minutes.minutes : 5.minutes

    def execute(_args)
      return unless SiteSetting.email_flows_enabled

      reclaim_stale_processing_rows
      claim_and_enqueue
    end

    private

    def reclaim_stale_processing_rows
      stale_cutoff = SiteSetting.email_flows_processing_stale_minutes.minutes.ago
      EmailFlowQueueItem
        .where(status: "processing")
        .where("locked_at < ?", stale_cutoff)
        .update_all(status: "queued", locked_at: nil)
    end

    def claim_and_enqueue
      limit     = SiteSetting.email_flows_claim_rows_per_run
      chunk     = SiteSetting.email_flows_batch_chunk_size

      ids = DB.query_single(<<~SQL, limit)
        UPDATE email_flow_queue
        SET    status    = 'processing',
               locked_at = NOW()
        WHERE  id IN (
          SELECT id
          FROM   email_flow_queue
          WHERE  status     = 'queued'
            AND  not_before <= NOW()
          ORDER  BY id
          LIMIT  ?
          FOR UPDATE SKIP LOCKED
        )
        RETURNING id
      SQL

      return if ids.blank?

      ids.each_slice(chunk) do |batch|
        ::Jobs.enqueue(:email_flow_send_batch, queue_ids: batch)
      end
    end
  end
end
