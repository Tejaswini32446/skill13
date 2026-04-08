import React, { useState, useEffect } from 'react';
import './App.css';

const API_BASE_URL = process.env.REACT_APP_API_URL || 'http://localhost:8080';

function App() {
  const [employees, setEmployees] = useState([]);
  const [health, setHealth] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [form, setForm] = useState({ name: '', department: '', salary: '' });
  const [activeTab, setActiveTab] = useState('employees');

  useEffect(() => {
    checkHealth();
    fetchEmployees();
  }, []);

  const checkHealth = async () => {
    try {
      const res = await fetch(`${API_BASE_URL}/api/health`);
      const data = await res.json();
      setHealth(data);
    } catch (err) {
      setHealth({ status: 'DOWN', message: 'Cannot connect to backend' });
    }
  };

  const fetchEmployees = async () => {
    setLoading(true);
    try {
      const res = await fetch(`${API_BASE_URL}/api/employees`);
      const data = await res.json();
      setEmployees(data);
    } catch (err) {
      setError('Failed to load employees');
    } finally {
      setLoading(false);
    }
  };

  const addEmployee = async (e) => {
    e.preventDefault();
    try {
      const res = await fetch(`${API_BASE_URL}/api/employees`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(form),
      });
      const data = await res.json();
      setEmployees([...employees, data]);
      setForm({ name: '', department: '', salary: '' });
    } catch (err) {
      setError('Failed to add employee');
    }
  };

  const deleteEmployee = async (id) => {
    try {
      await fetch(`${API_BASE_URL}/api/employees/${id}`, { method: 'DELETE' });
      setEmployees(employees.filter((e) => e.id !== id));
    } catch (err) {
      setError('Failed to delete employee');
    }
  };

  return (
    <div className="app">
      <header className="header">
        <h1>Employee Management System</h1>
        <div className={`status-badge ${health?.status === 'UP' ? 'up' : 'down'}`}>
          Backend: {health?.status || 'Checking...'}
        </div>
      </header>

      <div className="tabs">
        <button className={activeTab === 'employees' ? 'active' : ''} onClick={() => setActiveTab('employees')}>Employees</button>
        <button className={activeTab === 'add' ? 'active' : ''} onClick={() => setActiveTab('add')}>Add Employee</button>
        <button className={activeTab === 'env' ? 'active' : ''} onClick={() => setActiveTab('env')}>Environment</button>
      </div>

      {error && <div className="error-banner">{error} <button onClick={() => setError('')}>✕</button></div>}

      {activeTab === 'employees' && (
        <div className="panel">
          <h2>All Employees ({employees.length})</h2>
          {loading ? <div className="spinner">Loading...</div> : (
            <table className="table">
              <thead>
                <tr><th>ID</th><th>Name</th><th>Department</th><th>Salary</th><th>Action</th></tr>
              </thead>
              <tbody>
                {employees.length === 0 ? (
                  <tr><td colSpan="5" style={{textAlign:'center',color:'#888'}}>No employees yet. Add some!</td></tr>
                ) : employees.map((emp) => (
                  <tr key={emp.id}>
                    <td>{emp.id}</td>
                    <td>{emp.name}</td>
                    <td><span className="dept-badge">{emp.department}</span></td>
                    <td>${Number(emp.salary).toLocaleString()}</td>
                    <td><button className="btn-danger" onClick={() => deleteEmployee(emp.id)}>Delete</button></td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      )}

      {activeTab === 'add' && (
        <div className="panel">
          <h2>Add New Employee</h2>
          <form onSubmit={addEmployee} className="form">
            <div className="form-group">
              <label>Name</label>
              <input required value={form.name} onChange={e => setForm({...form, name: e.target.value})} placeholder="John Doe" />
            </div>
            <div className="form-group">
              <label>Department</label>
              <select required value={form.department} onChange={e => setForm({...form, department: e.target.value})}>
                <option value="">Select Department</option>
                {['Engineering','Marketing','HR','Finance','Operations','Sales'].map(d => <option key={d}>{d}</option>)}
              </select>
            </div>
            <div className="form-group">
              <label>Salary</label>
              <input type="number" required value={form.salary} onChange={e => setForm({...form, salary: e.target.value})} placeholder="50000" />
            </div>
            <button type="submit" className="btn-primary">Add Employee</button>
          </form>
        </div>
      )}

      {activeTab === 'env' && (
        <div className="panel">
          <h2>Environment Configuration</h2>
          <table className="table">
            <thead><tr><th>Variable</th><th>Value</th></tr></thead>
            <tbody>
              <tr><td>REACT_APP_API_URL</td><td><code>{process.env.REACT_APP_API_URL || '(not set — using default)'}</code></td></tr>
              <tr><td>NODE_ENV</td><td><code>{process.env.NODE_ENV}</code></td></tr>
              <tr><td>API Base URL (active)</td><td><code>{API_BASE_URL}</code></td></tr>
              <tr><td>Backend Status</td><td><code>{health?.status}</code></td></tr>
              <tr><td>Backend Message</td><td><code>{health?.message}</code></td></tr>
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}

export default App;
