// reset-database.js - v4.0 з підтримкою schedule_type
const { Pool } = require('pg');
require('dotenv').config();

// ============ SECURITY: Validate required environment variables ============
const requiredEnvVars = ['DB_HOST', 'DB_PORT', 'DB_NAME', 'DB_USER', 'DB_PASSWORD'];
const missingEnvVars = requiredEnvVars.filter(v => !process.env[v]);

if (missingEnvVars.length > 0) {
  console.error('❌ Missing required environment variables:', missingEnvVars.join(', '));
  console.error('\n💡 Please set these variables in your .env file:');
  missingEnvVars.forEach(v => console.error(`   ${v}=your-value`));
  process.exit(1);
}

// ============ DATABASE CONNECTION ============
const pool = new Pool({
  user: process.env.DB_USER,
  host: process.env.DB_HOST,
  database: process.env.DB_NAME,
  password: process.env.DB_PASSWORD,
  port: parseInt(process.env.DB_PORT),
  max: 5,
  connectionTimeoutMillis: 5000,
});

async function resetDatabase() {
  const client = await pool.connect();
  
  try {
    console.log('🗑️  Видаляємо старі таблиці...');
    
    await client.query('DROP TABLE IF EXISTS energy_mode_history CASCADE');
    await client.query('DROP TABLE IF EXISTS energy_schedules CASCADE');
    await client.query('DROP TABLE IF EXISTS device_energy_modes CASCADE');
    await client.query('DROP TABLE IF EXISTS device_settings CASCADE');
    await client.query('DROP TABLE IF EXISTS daily_energy CASCADE');
    await client.query('DROP TABLE IF EXISTS energy_data CASCADE');
    await client.query('DROP TABLE IF EXISTS device_history CASCADE');
    await client.query('DROP TABLE IF EXISTS user_devices CASCADE');
    await client.query('DROP TABLE IF EXISTS devices CASCADE');
    await client.query('DROP TABLE IF EXISTS users CASCADE');
    
    console.log('✅ Старі таблиці видалено');
    
    console.log('🏗️  Створюємо нові таблиці...');
    
    // Користувачі
    await client.query(`
      CREATE TABLE users (
        id SERIAL PRIMARY KEY,
        google_id VARCHAR(255) UNIQUE NOT NULL,
        email VARCHAR(255) UNIQUE NOT NULL,
        name VARCHAR(255),
        picture TEXT,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        last_login TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    `);
    console.log('✅ Таблиця users створена');
    
    // Пристрої
    await client.query(`
      CREATE TABLE devices (
        id SERIAL PRIMARY KEY,
        device_id VARCHAR(255) UNIQUE NOT NULL,
        name VARCHAR(255),
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    `);
    console.log('✅ Таблиця devices створена');
    
    // Зв'язок користувач-пристрій
    await client.query(`
      CREATE TABLE user_devices (
        id SERIAL PRIMARY KEY,
        user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
        device_id INTEGER REFERENCES devices(id) ON DELETE CASCADE,
        is_owner BOOLEAN DEFAULT false,
        added_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(user_id, device_id)
      )
    `);
    console.log('✅ Таблиця user_devices створена');
    
    // Історія пристроїв
    await client.query(`
      CREATE TABLE device_history (
        id SERIAL PRIMARY KEY,
        device_id VARCHAR(255),
        relay_state BOOLEAN,
        wifi_rssi INTEGER,
        uptime INTEGER,
        free_heap INTEGER,
        timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    `);
    console.log('✅ Таблиця device_history створена');
    
    // Енергетичні дані
    await client.query(`
      CREATE TABLE energy_data (
        id SERIAL PRIMARY KEY,
        device_id VARCHAR(255) NOT NULL,
        power_kw DECIMAL(10,3) NOT NULL DEFAULT 0,
        energy_kwh DECIMAL(12,3) NOT NULL DEFAULT 0,
        timestamp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        created_at DATE NOT NULL DEFAULT CURRENT_DATE
      )
    `);
    console.log('✅ Таблиця energy_data створена');
    
    // Денна енергія
    await client.query(`
      CREATE TABLE daily_energy (
        id SERIAL PRIMARY KEY,
        device_id VARCHAR(255) NOT NULL,
        date DATE NOT NULL,
        total_energy_kwh DECIMAL(10,3) NOT NULL,
        max_power_kw DECIMAL(10,3),
        avg_power_kw DECIMAL(10,3),
        data_points INTEGER DEFAULT 0,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        CONSTRAINT daily_energy_unique UNIQUE (device_id, date)
      )
    `);
    console.log('✅ Таблиця daily_energy створена');
    
    // Режими енергії пристроїв
    await client.query(`
      CREATE TABLE device_energy_modes (
        id SERIAL PRIMARY KEY,
        device_id VARCHAR(255) UNIQUE NOT NULL,
        current_mode VARCHAR(50) NOT NULL DEFAULT 'solar',
        last_changed TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        changed_by VARCHAR(50) DEFAULT 'manual',
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        CONSTRAINT valid_energy_mode CHECK (current_mode IN ('solar', 'grid'))
      )
    `);
    console.log('✅ Таблиця device_energy_modes створена');
    
    // Налаштування пристроїв (опалення тощо)
    await client.query(`
      CREATE TABLE device_settings (
        id SERIAL PRIMARY KEY,
        device_id VARCHAR(255) UNIQUE NOT NULL,
        heating_enabled BOOLEAN DEFAULT false,
        heating_temperature DECIMAL(4,1) DEFAULT 22.0,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    `);
    console.log('✅ Таблиця device_settings створена');
    
    // Розклади енергії - з schedule_type для сумісності
    await client.query(`
      CREATE TABLE energy_schedules (
        id SERIAL PRIMARY KEY,
        device_id VARCHAR(255) NOT NULL,
        user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
        name VARCHAR(255) NOT NULL,
        target_mode VARCHAR(50) NOT NULL,
        
        -- Тип розкладу (range за замовчуванням)
        schedule_type VARCHAR(20) NOT NULL DEFAULT 'range',
        
        -- Для TIME розкладу (опційно)
        hour INTEGER CHECK (hour IS NULL OR (hour >= 0 AND hour <= 23)),
        minute INTEGER CHECK (minute IS NULL OR (minute >= 0 AND minute <= 59)),
        
        -- Для RANGE розкладу
        start_hour INTEGER CHECK (start_hour IS NULL OR (start_hour >= 0 AND start_hour <= 23)),
        start_minute INTEGER CHECK (start_minute IS NULL OR (start_minute >= 0 AND start_minute <= 59)),
        end_hour INTEGER CHECK (end_hour IS NULL OR (end_hour >= 0 AND end_hour <= 23)),
        end_minute INTEGER CHECK (end_minute IS NULL OR (end_minute >= 0 AND end_minute <= 59)),
        secondary_mode VARCHAR(50) CHECK (secondary_mode IS NULL OR secondary_mode IN ('solar', 'grid')),
        
        -- Загальні поля
        repeat_type VARCHAR(50) NOT NULL DEFAULT 'daily',
        repeat_days INTEGER[] DEFAULT NULL,
        is_enabled BOOLEAN DEFAULT true,
        last_executed TIMESTAMP DEFAULT NULL,
        next_execution TIMESTAMP DEFAULT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        
        CONSTRAINT valid_target_mode CHECK (target_mode IN ('solar', 'grid')),
        CONSTRAINT valid_repeat_type CHECK (repeat_type IN ('once', 'daily', 'weekly', 'weekdays', 'weekends')),
        CONSTRAINT valid_schedule_type CHECK (schedule_type IN ('time', 'range'))
      )
    `);
    console.log('✅ Таблиця energy_schedules створена');
    
    // Історія перемикань
    await client.query(`
      CREATE TABLE energy_mode_history (
        id SERIAL PRIMARY KEY,
        device_id VARCHAR(255) NOT NULL,
        from_mode VARCHAR(50),
        to_mode VARCHAR(50) NOT NULL,
        changed_by VARCHAR(50) NOT NULL,
        schedule_id INTEGER REFERENCES energy_schedules(id) ON DELETE SET NULL,
        timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        CONSTRAINT valid_from_mode CHECK (from_mode IN ('solar', 'grid', NULL)),
        CONSTRAINT valid_to_mode CHECK (to_mode IN ('solar', 'grid'))
      )
    `);
    console.log('✅ Таблиця energy_mode_history створена');
    
    // Створюємо індекси
    console.log('📇 Створюємо індекси...');
    
    await client.query('CREATE INDEX idx_users_google_id ON users(google_id)');
    await client.query('CREATE INDEX idx_users_email ON users(email)');
    await client.query('CREATE INDEX idx_devices_device_id ON devices(device_id)');
    await client.query('CREATE INDEX idx_device_history_device_id_timestamp ON device_history(device_id, timestamp DESC)');
    await client.query('CREATE INDEX idx_user_devices_user_id ON user_devices(user_id)');
    await client.query('CREATE INDEX idx_user_devices_device_id ON user_devices(device_id)');
    
    // Індекси для енергії
    await client.query('CREATE INDEX idx_energy_data_device_id ON energy_data(device_id)');
    await client.query('CREATE INDEX idx_energy_data_timestamp ON energy_data(timestamp DESC)');
    await client.query('CREATE INDEX idx_energy_data_device_timestamp ON energy_data(device_id, timestamp DESC)');
    await client.query('CREATE INDEX idx_energy_data_created_at ON energy_data(created_at DESC)');
    await client.query('CREATE INDEX idx_daily_energy_device_id ON daily_energy(device_id)');
    await client.query('CREATE INDEX idx_daily_energy_date ON daily_energy(date DESC)');
    
    // Індекси для режимів
    await client.query('CREATE INDEX idx_energy_modes_device_id ON device_energy_modes(device_id)');
    await client.query('CREATE INDEX idx_schedules_device_id ON energy_schedules(device_id)');
    await client.query('CREATE INDEX idx_schedules_user_id ON energy_schedules(user_id)');
    await client.query('CREATE INDEX idx_schedules_enabled ON energy_schedules(is_enabled)');
    await client.query('CREATE INDEX idx_schedules_type ON energy_schedules(schedule_type)');
    await client.query('CREATE INDEX idx_history_device_id ON energy_mode_history(device_id)');
    await client.query('CREATE INDEX idx_history_timestamp ON energy_mode_history(timestamp DESC)');
    
    console.log('✅ Індекси створено');
    
    console.log('\n✅ База даних успішно створена!');
    console.log('\n📋 Архітектура v4.0:');
    console.log('   • RANGE розклади (діапазон часу)');
    console.log('   • Поза діапазоном - автоматично протилежний режим');
    console.log('   • Опалення (heating) для кожного пристрою окремо');
    console.log('   • Оптимізовані індекси для швидких запитів');
    console.log('\n💡 Наступні кроки:');
    console.log('   1. Запустіть сервер: npm start');
    console.log('   2. Перевірте підключення: curl http://localhost:8080/health');
    
  } catch (error) {
    console.error('❌ Помилка при створенні БД:', error.message);
    console.error('\n🔍 Деталі помилки:', error);
    process.exit(1);
  } finally {
    client.release();
    pool.end();
  }
}

// Виведення інформації перед запуском
console.log('🔄 Solar Controller - Database Reset Tool v4.0');
console.log('==============================================');
console.log('⚠️  WARNING: This will DELETE ALL DATA in the database!');
console.log('📊 Database:', process.env.DB_NAME);
console.log('🖥️  Host:', process.env.DB_HOST);
console.log('==============================================\n');

// Запускаємо скрипт
resetDatabase().catch(error => {
  console.error('Fatal error:', error);
  process.exit(1);
});