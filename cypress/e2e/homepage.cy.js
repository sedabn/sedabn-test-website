describe('Homepage - Smoke Tests', () => {
  beforeEach(() => {
    cy.visit('/');
  });

  it('should display the homepage successfully', () => {
    cy.title().should('eq', 'sedabn.');

    cy.get('h1').should('be.visible').and('contain.text', 'Something new');

    cy.get('.status').should('be.visible').and('contain.text', 'Website is live');

    cy.get('footer').should('be.visible').and('contain.text', 'sedabn.com');
    cy.get('[data-testid="environment-label"]').should('be.visible').and('contain.text', 'A new homepage experience.');
  });
});
