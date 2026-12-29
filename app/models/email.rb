class Email < ApplicationRecord
  has_many :email_visits
  has_many :visits, through: :email_visits

  REMINDER_TEMPLATES = %w[reminder deadline_soon_reminder].freeze

  # What the managers of a pool get to see of the e-mails of a user: the
  # reminders of this pool, and of those only what the lists show. A user
  # receives other e-mails, from other pools and from other parts of leihs;
  # those and the texts are none of the pool's business.
  scope :reminders_of_pool, lambda { |inventory_pool|
    where(source_pool_id: inventory_pool.id, template: REMINDER_TEMPLATES)
      .select(:id, :subject, :created_at, :updated_at)
  }
end
