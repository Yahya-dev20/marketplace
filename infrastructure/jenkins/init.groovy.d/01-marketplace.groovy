import com.cloudbees.plugins.credentials.CredentialsScope
import com.cloudbees.plugins.credentials.SystemCredentialsProvider
import com.cloudbees.plugins.credentials.domains.Domain
import hudson.plugins.git.BranchSpec
import hudson.plugins.git.GitSCM
import hudson.plugins.git.UserRemoteConfig
import hudson.security.FullControlOnceLoggedInAuthorizationStrategy
import hudson.security.HudsonPrivateSecurityRealm
import hudson.triggers.SCMTrigger
import jenkins.model.Jenkins
import org.jenkinsci.plugins.plaincredentials.impl.StringCredentialsImpl
import org.jenkinsci.plugins.workflow.cps.CpsScmFlowDefinition
import org.jenkinsci.plugins.workflow.job.WorkflowJob
import hudson.util.Secret

def jenkins = Jenkins.get()
def adminPassword = System.getenv('JENKINS_ADMIN_PASSWORD')
def demoUsername = System.getenv('JENKINS_DEMO_USERNAME')
def demoPassword = System.getenv('JENKINS_DEMO_PASSWORD')
def dbPassword = System.getenv('POSTGRES_PASSWORD')
def sonarToken = System.getenv('SONAR_TOKEN')
if (!adminPassword || !dbPassword) {
    throw new IllegalStateException('JENKINS_ADMIN_PASSWORD and POSTGRES_PASSWORD are required')
}

if (!(jenkins.securityRealm instanceof HudsonPrivateSecurityRealm)) {
    def realm = new HudsonPrivateSecurityRealm(false)
    realm.createAccount('admin', adminPassword)
    jenkins.setSecurityRealm(realm)
}
def realm = (HudsonPrivateSecurityRealm) jenkins.securityRealm
if (demoUsername && demoPassword && !realm.getAllUsers().any { it.id == demoUsername }) {
    realm.createAccount(demoUsername, demoPassword)
}
def authorization = new FullControlOnceLoggedInAuthorizationStrategy()
authorization.setAllowAnonymousRead(false)
jenkins.setAuthorizationStrategy(authorization)
jenkins.setNumExecutors(1)

def store = SystemCredentialsProvider.getInstance().getStore()
def credentialId = 'marketplace-db-password'
if (!store.getCredentials(Domain.global()).any { it.id == credentialId }) {
    store.addCredentials(Domain.global(), new StringCredentialsImpl(
        CredentialsScope.GLOBAL, credentialId, 'Local CI PostgreSQL password', Secret.fromString(dbPassword)
    ))
}
if (sonarToken && !store.getCredentials(Domain.global()).any { it.id == 'sonarqube-token' }) {
    store.addCredentials(Domain.global(), new StringCredentialsImpl(
        CredentialsScope.GLOBAL, 'sonarqube-token', 'Local SonarQube analysis token', Secret.fromString(sonarToken)
    ))
}

def job = jenkins.getItem('marketplace-ci')
if (job == null) {
    job = jenkins.createProject(WorkflowJob, 'marketplace-ci')
}
def remote = new UserRemoteConfig('https://github.com/yahya-dev20/marketplace.git', null, null, null)
def scm = new GitSCM([remote], [new BranchSpec('*/main')], false, [], null, null, [])
def definition = new CpsScmFlowDefinition(scm, 'Jenkinsfile')
definition.setLightweight(true)
job.setDefinition(definition)
job.addTrigger(new SCMTrigger('H/2 * * * *'))
job.save()
jenkins.save()
