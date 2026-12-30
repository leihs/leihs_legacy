class User < ApplicationRecord
  include ProcurementAccess
  include Delegation::User
  include DefaultPagination

  before_create do
    # not as general validation because of first admin user
    # feature (only email and password)
    if delegation?
      unless firstname
        raise "Firstname can't be blank"
      end
    elsif !firstname or !lastname or !email
      raise "Firstname and lastname can't be blank"
    end
  end

  serialize :settings, coder: YAML
  store_accessor :settings, [:latest_inventory_pool_id_before_logout,
                             :start_screen]

  belongs_to :language, primary_key: :locale, foreign_key: :language_locale

  has_many :orders

  has_many :suspensions

  has_many :access_rights, dependent: :restrict_with_exception

  has_many(:inventory_pools,
           -> { distinct }, through: :access_rights) do
    def with_borrowable_items
      joins(:items)
        .where(items: { retired: nil, is_borrowable: true, parent_id: nil })
    end

    # get the inventory pools managed by the current user
    def managed(role = [:inventory_manager, :lending_manager, :group_manager])
      where(access_rights: { role: role })
    end
  end

  has_many :items, -> { distinct }, through: :inventory_pools
  has_many(:models, -> { distinct }, through: :inventory_pools) do
    def borrowable
      where(items: { retired: nil, is_borrowable: true, parent_id: nil })
        .joins("INNER JOIN (#{Entitlement.query}) AS pwg " \
               'ON models.id = pwg.model_id ' \
               'AND inventory_pools.id = pwg.inventory_pool_id ' \
               'AND pwg.quantity > 0 ' \
               'AND (pwg.entitlement_group_id IN ' \
               '(SELECT entitlement_group_id FROM entitlement_groups_users ' \
               "WHERE user_id = '#{proxy_association.owner.id}') " \
               'OR pwg.entitlement_group_id IS NULL)')
    end
  end

  has_many(:categories, -> { distinct }, through: :models) do
    def with_borrowable_items
      where(items: { retired: nil, is_borrowable: true, parent_id: nil })
      .joins("INNER JOIN (#{Entitlement.query}) AS pwg " \
             'ON models.id = pwg.model_id ' \
             'AND inventory_pools.id = pwg.inventory_pool_id ' \
             'AND pwg.quantity > 0 ' \
             'AND (pwg.entitlement_group_id IN ' \
               '(SELECT entitlement_group_id FROM entitlement_groups_users ' \
               "WHERE user_id = '#{proxy_association.owner.id}') " \
                 'OR pwg.entitlement_group_id IS NULL)')
    end
  end

  def all_categories
    borrowable_categories = categories.with_borrowable_items
    ancestors = Category.ancestors_of_multiple(borrowable_categories)
    [borrowable_categories, ancestors].flatten.uniq
  end

  # temp#  has_many :templates, :through => :inventory_pools
  def templates
    inventory_pools.flat_map(&:templates).sort
  end

  def start_screen(path = nil)
    if path
      self.settings[:start_screen] = path
      return self.save
    else
      self.settings[:start_screen]
    end
  end

  has_many :emails
  has_many :reservations, dependent: :restrict_with_exception
  has_many :contracts
  has_many :item_lines, dependent: :restrict_with_exception
  has_many :option_lines, dependent: :restrict_with_exception
  has_many :visits

  # tmp#2#, :finder_sql => 'SELECT * FROM groups
  # INNER JOIN groups_users ON groups.id = groups_users.entitlement_group_id
  # OR entitlement_groups.inventory_pool_id IS
  # NULL WHERE (groups_users.user_id = #{id})'
  has_and_belongs_to_many :entitlement_groups do
    def with_general
      to_a + [EntitlementGroup::GENERAL_GROUP_ID]
    end
  end

  ################################################

  before_save do
    self.language ||= Language.default_language
  end

  ################################################

  SEARCHABLE_FIELDS = %w(login firstname lastname badge_id)

  scope :search, lambda { |query|
    sql = all
    return sql if query.blank?
    sql = sql.distinct.joins(<<-SQL)
      LEFT JOIN delegations_users AS du ON du.delegation_id = users.id
      LEFT JOIN users AS u2 ON du.user_id = u2.id
    SQL
    u2_table = Arel::Table.new(:u2)

    query.split.each do|q|
      q = "%#{q}%"
      sql = sql.where(arel_table[:login].matches(q)
                      .or(arel_table[:firstname].matches(q))
                      .or(arel_table[:lastname].matches(q))
                      .or(arel_table[:badge_id].matches(q))
                      .or(arel_table[:org_id].matches(q))
                      .or(u2_table[:login].matches(q))
                      .or(u2_table[:firstname].matches(q))
                      .or(u2_table[:lastname].matches(q))
                      .or(u2_table[:badge_id].matches(q))
                      .or(u2_table[:org_id].matches(q))
                     )
    end
    sql
  }

  # the values of the parameter `role` of the filter, they are names of scopes
  ROLE_FILTERS = \
    (AccessRight::ROLES_HIERARCHY.map { |r| r.to_s.pluralize } + ['admins']).freeze

  def self.filter(params, inventory_pool = nil)
    if inventory_pool and params[:all].blank?
      users = if params[:suspended] == 'true'
                inventory_pool.suspended_users
              else
                inventory_pool.users
              end
      unless params[:delegation_id].blank?
        users = users.find(params[:delegation_id]).delegated_users
      end
      unless params[:role].blank?
        users = if ROLE_FILTERS.include?(params[:role].to_s)
                  users.public_send(params[:role].to_s)
                else
                  users.none
                end
      end
    else
      users = all
    end

    users = users.admins if params[:role] == 'admins'
    users = users.as_delegations if params[:type] == 'delegation'
    users = users.not_as_delegations if params[:type] == 'user'
    users = users.where(id: params[:ids]) if params[:ids]
    users = users.search(params[:search_term]) if params[:search_term]
    users = users.order(User.arel_table[:firstname].asc)
    users = users.default_paginate params unless params[:paginate] == 'false'
    users
  end

  ################################################

  scope :admins, -> { where(is_admin: true) }

  AccessRight::ROLES_HIERARCHY.each do |role|
    scope(
      role.to_s.pluralize.to_sym,
      -> { joins(:access_rights).where(access_rights: { role: role }).distinct }
    )
  end

  ################################################

  def to_s
    name
  end

  def name
    "#{firstname} #{lastname}".strip
  end

  def short_name
    if delegation?
      name
    else
      "#{firstname.presence && firstname[0] + '.'} #{lastname}"
        .strip.presence \
        || self.login.to_s.strip.presence \
        || self.email
    end
  end

  ################################################

  def email
    if delegation?
      delegator_user.email.presence
    else
      read_attribute(:email).presence
    end
  end

  def alternative_email
    if delegation?
      delegator_user.secondary_email.presence
    else
      secondary_email.presence
    end
  end

  def email_addresses
    [email, alternative_email].compact.uniq
  end

  def image_url
    img256_url
  end

  def address
    read_attribute(:address).try(:chomp, ', ')
  end

  ################################################

  def self.remind_and_suspend_all
    # TODO: dry
    grouped_reservation_visits = \
      Visit
        .take_back_overdue
        .flat_map { |visit| visit.reservations.not_dropped_off_at_pickup_location.map { |vl| [vl, visit] } }
        .group_by do |(vl, _visit)|
          { inventory_pool: vl.inventory_pool,
            user_id: (vl.delegated_user_id || vl.user_id) }
        end
    grouped_reservation_visits.each_pair do |k, reservation_visits|
      user = User.find(k[:user_id])
      reservations = reservation_visits.map(&:first)
      visit_ids = reservation_visits.map { |(_vl, visit)| visit.id }.uniq
      user.remind(reservations, visit_ids)
    end
    # TODO: dry
    grouped_reservations = \
      Visit
        .take_back_overdue
        .flat_map { |visit| visit.reservations.not_dropped_off_at_pickup_location }
        .group_by do |vl|
          { inventory_pool: vl.inventory_pool, user_id: vl.user_id }
        end
    grouped_reservations.each_pair do |k, reservations|
      user = User.find(k[:user_id])
      user.automatic_suspend(k[:inventory_pool])
    end
  end

  def self.send_deadline_soon_reminder_to_everybody
    grouped_reservation_visits = \
      Visit
        .take_back
        .where('date = ?', Date.tomorrow)
        .flat_map { |visit| visit.reservations.not_dropped_off_at_pickup_location.map { |vl| [vl, visit] } }
        .group_by do |(vl, _visit)|
          { inventory_pool: vl.inventory_pool,
            user_id: (vl.delegated_user_id || vl.user_id) }
        end
    grouped_reservation_visits.each_pair do |k, reservation_visits|
      user = User.find(k[:user_id])
      reservations = reservation_visits.map(&:first)
      visit_ids = reservation_visits.map { |(_vl, visit)| visit.id }.uniq
      user.send_deadline_soon_reminder(reservations, visit_ids)
    end
  end

  def automatic_suspend(inventory_pool)
    if inventory_pool.automatic_suspension? and not suspended?(inventory_pool)
      Suspension.find_or_initialize_by(
        inventory_pool: inventory_pool,
        user: self).update(
          suspended_until: AccessRight::AUTOMATIC_SUSPENSION_DATE,
          suspended_reason: inventory_pool.automatic_suspension_reason)
      puts "Suspended: #{self.name} on #{inventory_pool} for overdue take back"
    end
  end

  def remind(reservations, visit_ids)
    unless reservations.empty?
      begin
        Mailer.remind_user(self, reservations, visit_ids)
        puts "Reminded: #{self.name}"
        true
      rescue Exception => exception
        puts "Failed to remind: #{self.name}"
        # archive problem in the log, so the admin/developper
        # can look up what happened
        logger.error "#{exception}\n    #{exception.backtrace.join("\n    ")}"
        false
      end
    end
  end

  def send_deadline_soon_reminder(reservations, visit_ids, _reminder_user = self)
    unless reservations.empty?
      begin
        Mailer.deadline_soon_reminder(self, reservations, visit_ids)
        puts "Deadline soon: #{self.name}"
      rescue
        puts "Couldn't send reminder: #{self.name}"
      end
    end
  end

  #################### Start role_requirement

  # TODO: refactor has_role? to role?
  def has_role?(role, inventory_pool = nil)
    role = role.to_sym
    roles = if inventory_pool
              access_rights.where(inventory_pool_id: inventory_pool)
            else
              access_rights
            end.active.collect(&:role)

    if AccessRight::ROLES_HIERARCHY.include? role
      i = AccessRight::ROLES_HIERARCHY.index role
      (roles & AccessRight::ROLES_HIERARCHY).any? do |r|
        AccessRight::ROLES_HIERARCHY.index(r) >= i
      end
    else
      roles.include? role
    end
  end

  def access_right_for(ip)
    access_rights.active.find_by(inventory_pool_id: ip)
  end

  def suspended?(ip)
    suspensions.where(inventory_pool_id: ip)
      .where('suspended_until >= ?', Date.today).exists?
  end

  def current_suspensions(ip)
    suspensions.where(inventory_pool_id: ip)
      .where("suspended_until >= ?", Date.today)
  end

  #################### End role_requirement

  def deletable?
    orders.empty? and contracts.empty? and access_rights.active.empty?
  end

  ############################################

  def timeout?
    reservations
      .unsubmitted
      .where('updated_at < ?',
             Time.zone.now - Setting.first.timeout_minutes.minutes)
      .exists?
  end

  def system_admin?
    self.is_system_admin
  end
end
