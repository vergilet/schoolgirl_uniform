# A custom store, as an app might write one.
class HashStore
  def self.instance
    @instance ||= new
  end

  def initialize
    @data = {}
  end

  def read(key)
    @data[key]
  end

  def write(key, data)
    @data[key] = data
  end

  def delete(key)
    @data.delete(key)
  end

  def clear
    @data.clear
  end

  def keys
    @data.keys
  end
end
