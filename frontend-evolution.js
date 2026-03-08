// Evolution API - JavaScript Helper Functions
// Copia este código en tu frontend

class EvolutionAPI {
    constructor(apiKey, baseUrl = 'http://localhost:8080') {
        this.apiKey = apiKey;
        this.baseUrl = baseUrl;
    }

    // Crear una nueva instancia
    async createInstance(instanceName, options = {}) {
        try {
            const response = await fetch(`${this.baseUrl}/instance/create`, {
                method: 'POST',
                headers: {
                    'apikey': this.apiKey,
                    'Content-Type': 'application/json'
                },
                body: JSON.stringify({
                    instanceName: instanceName,
                    token: '',
                    qrcode: true,
                    integration: 'WHATSAPP-BAILEYS',
                    ...options
                })
            });

            const data = await response.json();
            if (!response.ok) {
                throw new Error(data.message || data.error || 'Error al crear instancia');
            }
            return data;
        } catch (error) {
            console.error('Error creando instancia:', error);
            throw error;
        }
    }

    // Obtener QR Code para conectar
    async getQRCode(instanceName) {
        try {
            const response = await fetch(`${this.baseUrl}/instance/connect/${instanceName}`, {
                method: 'GET',
                headers: {
                    'apikey': this.apiKey
                }
            });

            const data = await response.json();
            if (!response.ok) {
                throw new Error(data.message || data.error || 'Error al obtener QR Code');
            }
            return data;
        } catch (error) {
            console.error('Error obteniendo QR Code:', error);
            throw error;
        }
    }

    // Verificar estado de instancia
    async getStatus(instanceName) {
        try {
            const response = await fetch(`${this.baseUrl}/instance/fetchStatus/${instanceName}`, {
                method: 'GET',
                headers: {
                    'apikey': this.apiKey
                }
            });

            const data = await response.json();
            return data;
        } catch (error) {
            console.error('Error verificando estado:', error);
            throw error;
        }
    }

    // Listar todas las instancias
    async listInstances() {
        try {
            const response = await fetch(`${this.baseUrl}/instance/fetchInstances`, {
                method: 'GET',
                headers: {
                    'apikey': this.apiKey
                }
            });

            const data = await response.json();
            return Array.isArray(data) ? data : (data.instances || []);
        } catch (error) {
            console.error('Error listando instancias:', error);
            throw error;
        }
    }

    // Eliminar instancia
    async deleteInstance(instanceName) {
        try {
            const response = await fetch(`${this.baseUrl}/instance/delete/${instanceName}`, {
                method: 'DELETE',
                headers: {
                    'apikey': this.apiKey
                }
            });

            const data = await response.json();
            return data;
        } catch (error) {
            console.error('Error eliminando instancia:', error);
            throw error;
        }
    }

    // Desconectar instancia
    async logoutInstance(instanceName) {
        try {
            const response = await fetch(`${this.baseUrl}/instance/logout/${instanceName}`, {
                method: 'DELETE',
                headers: {
                    'apikey': this.apiKey
                }
            });

            const data = await response.json();
            return data;
        } catch (error) {
            console.error('Error desconectando instancia:', error);
            throw error;
        }
    }

    // Enviar mensaje (ejemplo)
    async sendMessage(instanceName, phoneNumber, message) {
        try {
            const response = await fetch(`${this.baseUrl}/message/sendText/${instanceName}`, {
                method: 'POST',
                headers: {
                    'apikey': this.apiKey,
                    'Content-Type': 'application/json'
                },
                body: JSON.stringify({
                    number: phoneNumber,
                    textMessage: {
                        text: message
                    }
                })
            });

            const data = await response.json();
            return data;
        } catch (error) {
            console.error('Error enviando mensaje:', error);
            throw error;
        }
    }
}

// Ejemplo de uso:
// const evolution = new EvolutionAPI('tu-api-key-aqui');
// 
// // Crear instancia
// await evolution.createInstance('mi-instancia');
// 
// // Obtener QR Code
// const qrData = await evolution.getQRCode('mi-instancia');
// console.log('QR Base64:', qrData.base64);
// 
// // Verificar estado
// const status = await evolution.getStatus('mi-instancia');
// console.log('Estado:', status);

// Exportar para uso en módulos ES6
if (typeof module !== 'undefined' && module.exports) {
    module.exports = EvolutionAPI;
}
