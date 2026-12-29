require 'rails_helper'

# The visits list and the tooltip of a visit show the managers of a pool
# which reminders the pool has sent to the user. A user receives other
# e-mails too: from other pools and from other parts of leihs. Of the
# reminders only what is shown is sent to the browser.
describe 'E-mails of a user shown to the managers of a pool', type: :request do
  def login_as(user)
    token = SecureRandom.uuid
    token_hash = Digest::SHA256.hexdigest(token)
    auth_system = AuthenticationSystem.find_by(type: 'password') ||
      AuthenticationSystem.create!(id: 'password',
                                   name: 'leihs password',
                                   type: 'password')
    UserSession.create!(user: user,
                        authentication_system: auth_system,
                        token_hash: token_hash)
    cookies[Leihs::Constants::USER_SESSION_COOKIE_NAME] = token
  end

  def create_email(attributes)
    Email.create!({ user_id: @user.id,
                    to_address: @user.email,
                    from_address: 'noreply@example.com',
                    subject: 'A subject',
                    body: 'A text' }.merge(attributes))
  end

  before :example do
    allow_any_instance_of(ActionController::Base)
      .to receive(:verify_authenticity_token).and_return(true)

    @inventory_pool = FactoryBot.create(:inventory_pool)
    @other_pool = FactoryBot.create(:inventory_pool)
    @manager = FactoryBot.create(:lending_manager,
                                  inventory_pool: @inventory_pool)
    login_as(@manager)

    items = Array.new(2) { FactoryBot.create(:item, owner: @inventory_pool) }
    contract = FactoryBot.create(:open_contract,
                                  inventory_pool: @inventory_pool,
                                  items: items,
                                  start_date: 5.days.ago.to_date,
                                  end_date: 2.days.ago.to_date)
    @user = contract.user
    @visit = Visit.take_back.find_by!(user_id: @user.id,
                                      inventory_pool_id: @inventory_pool.id)

    @reminder = create_email(subject: 'Reminder of the pool',
                             body: 'The text of the reminder',
                             template: 'reminder',
                             source_pool_id: @inventory_pool.id)
    @deadline_reminder = create_email(subject: 'Deadline reminder of the pool',
                                      template: 'deadline_soon_reminder',
                                      source_pool_id: @inventory_pool.id)
    @reminder_of_other_pool = create_email(subject: 'Reminder of the other pool',
                                           template: 'reminder',
                                           source_pool_id: @other_pool.id)
    @other_mail_of_pool = create_email(subject: 'Order approved',
                                       template: 'approved',
                                       source_pool_id: @inventory_pool.id)
    @mail_without_pool = create_email(subject: 'A mail from elsewhere',
                                      body: 'A text with the-secret-in-the-text')
  end

  def expect_reminders_of_the_pool_only(emails)
    expect(emails.map { |e| e['id'] })
      .to match_array [@reminder.id, @deadline_reminder.id]
    emails.each do |email|
      expect(email.keys).to match_array %w[id subject created_at updated_at]
    end
    expect(response.body).not_to include 'the-secret-in-the-text'
    expect(response.body).not_to include 'The text of the reminder'
    expect(response.body).not_to include 'A mail from elsewhere'
    expect(response.body).not_to include 'Reminder of the other pool'
  end

  it 'latest_reminder returns the reminders of the pool only, without the texts' do
    get "/manage/#{@inventory_pool.id}/latest_reminder",
        params: { user_id: @user.id, visit_id: @visit.id, format: :json }

    expect(response).to have_http_status(:ok)
    expect_reminders_of_the_pool_only JSON.parse(response.body)
  end

  it 'the visits list returns the reminders of the pool only, without the texts' do
    get "/manage/#{@inventory_pool.id}/visits",
        params: { format: :json, paginate: 'false', type: 'take_back',
                  offset: '0', limit: '20' }

    expect(response).to have_http_status(:ok)
    visit = JSON.parse(response.body).find { |v| v['id'] == @visit.id }
    expect(visit).to be_present
    expect_reminders_of_the_pool_only visit['emails']
  end
end
