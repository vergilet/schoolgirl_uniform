# A custom store, as an app might write one.
class HashStore
  def self.instance = (@instance ||= new)

  def initialize
    @data = {}
  end

  def read(key) = @data[key]
  def write(key, data) = (@data[key] = data)
  def delete(key) = @data.delete(key)
  def clear = @data.clear
  def keys = @data.keys
end
