class AddPlaceIdToShops < ActiveRecord::Migration[8.1]
  def change
    add_column :shops, :place_id, :string
    add_index :shops, :place_id, unique: true
  end
end
