# frozen_string_literal: true

namespace :truck_tracking do
  desc "Create the DynamoDB Local table for truck location history"
  task create_dynamodb_table: :environment do
    TruckTracking::History.new.create_table!
  end
end
