require 'rails_helper'

describe Mailer::User do
  before :example do
    @inventory_pool = FactoryBot.create(:inventory_pool)
    item = FactoryBot.create(:item, owner: @inventory_pool)
    contract = FactoryBot.create(:open_contract,
                                 inventory_pool: @inventory_pool,
                                 items: [item],
                                 start_date: 5.days.ago.to_date,
                                 end_date: Date.tomorrow)
    @reservation = contract.reservations.first
    @user = @reservation.user
    @default_from = SmtpSetting.first.default_from_address
  end

  { remind: 'reminder',
    deadline_soon_reminder: 'deadline_soon_reminder' }.each do |method, template|
    describe ".#{method}" do
      def send_mail(method, template)
        Mailer::User.public_send(method, @user, @inventory_pool, [@reservation], [])
        Email.find_by!(user_id: @user.id, template: template)
      end

      it "uses the inventory pool's email as from address" do
        expect(send_mail(method, template).from_address).to eq(@inventory_pool.email)
      end

      it 'falls back to the default from address when pool email is blank' do
        @inventory_pool.update_column(:email, '')
        expect(send_mail(method, template).from_address).to eq(@default_from)
      end
    end
  end

  describe '.email' do
    it 'creates an email with the given addresses, subject and body' do
      Mailer::User.email(@user, 'from@example.com', 'to@example.com', 'Hi', 'Body')

      email = Email.find_by!(user_id: @user.id)
      expect(email.from_address).to eq('from@example.com')
      expect(email.to_address).to eq('to@example.com')
      expect(email.subject).to eq('[leihs] Hi')
      expect(email.body).to eq('Body')
    end
  end
end
